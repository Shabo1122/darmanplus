import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/consultation_history.dart';
import 'package:darmaan/design_v2/discovery.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/profile.dart';
import 'package:darmaan/design_v2/splash.dart';
import 'package:darmaan/presentation/auth/screens/login/splash_screen.dart';
import 'package:darmaan/presentation/auth/screens/register/doctor_document_screen.dart';
import 'package:darmaan/presentation/auth/screens/register/doctor_verification_screen.dart';
import 'package:darmaan/presentation/home/doctor/screens/doctor_appointments_screen.dart';
import 'package:darmaan/presentation/home/doctor/screens/doctor_profile_screen.dart';
import 'package:darmaan/presentation/home/patient/repository/doctor_discovery_filter.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_details_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/medicines_announcement_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_home_screen.dart';
import 'package:darmaan/widgets/auth_customer_care_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
// ignore: depend_on_referenced_packages
import 'package:image_cropper_platform_interface/image_cropper_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _evidence = String.fromEnvironment('STAGE_C_QA_DIR');

class _VerificationPhotoCropper extends ImageCropperPlatform {
  @override
  Future<CroppedFile?> cropImage({
    required String sourcePath,
    int? maxWidth,
    int? maxHeight,
    CropAspectRatio? aspectRatio,
    ImageCompressFormat compressFormat = ImageCompressFormat.jpg,
    int compressQuality = 90,
    List<PlatformUiSettings>? uiSettings,
  }) async => CroppedFile(sourcePath);
}

final _doctors = [
  UserModel(
    uid: 'synthetic-a',
    name: 'Dr. Sara Example',
    role: UserRole.doctor,
    specialization: 'Cardiologist',
    experienceYears: 12,
    consultationFee: 1500,
    isAvailable: true,
    isDoctorVerified: true,
    spokenLanguageCodes: ['en', 'fa'],
  ),
  UserModel(
    uid: 'synthetic-b',
    name: 'Dr. Bilal Example',
    role: UserRole.doctor,
    specialization: 'Dermatologist',
    isAvailable: true,
    isDoctorVerified: true,
    spokenLanguageCodes: ['en', 'bal'],
  ),
];

Future<void> _waitForFixture(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(finder, findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<http.Response> Function(http.Request)? doctorFixtureBackend;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'discovery-widget-fixture',
      httpClient: MockClient((request) async {
        if (doctorFixtureBackend case final respond?) {
          return respond(request);
        }
        throw StateError('The signed-out discovery route must stay local.');
      }),
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        persistSession: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
    for (final (family, filename) in [
      ('V2 Outfit', 'Outfit'),
      ('V2 Vazirmatn', 'Vazirmatn'),
    ]) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/v2/fonts/$filename.ttf'))).load();
    }
  });

  tearDownAll(() => Supabase.instance.dispose());

  test('discovery normalizes text and intersects specialty and language', () {
    expect(
      DoctorDiscoveryFilter(' Dr.. SARA ').matches(_doctors.first),
      isTrue,
    );
    expect(DoctorDiscoveryFilter('cArDiO').matches(_doctors.first), isTrue);
    expect(
      DoctorDiscoveryFilter(
        'sar',
        specialty: 'cardio',
        language: 'fa',
      ).matches(_doctors.first),
      isTrue,
    );
    expect(
      DoctorDiscoveryFilter(
        'sar',
        specialty: 'cardio',
        language: 'bal',
      ).matches(_doctors.first),
      isFalse,
    );
    expect(
      UserModel.fromMap({
        'spoken_language_codes': ['fa', 'invalid', 'fa'],
      }).spokenLanguageCodes,
      ['fa'],
    );
    expect(UserModel.fromMap({}).spokenLanguageCodes, isEmpty);
  });

  testWidgets('new catalogue specialties appear and can be filtered', (
    tester,
  ) async {
    final incoming = UserModel(
      uid: 'synthetic-radiologist',
      name: 'Dr. Radiology Example',
      role: UserRole.doctor,
      specialization: 'Radiologist',
      spokenLanguageCodes: ['en', 'ur', 'bal'],
    );
    final unlisted = UserModel(
      uid: 'synthetic-travel-medicine',
      name: 'Dr. Travel Example',
      role: UserRole.doctor,
      specialization: 'Travel Medicine Consultant',
      spokenLanguageCodes: ['en'],
    );
    var catalogue = _doctors;
    await tester.pumpWidget(
      MaterialApp(
        home: PatientHomeScreen(loadGuestCatalogue: () async => catalogue),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Search...'));
    await tester.pumpAndSettle();
    final specialty = find.byKey(const ValueKey('specialty:radiologist'));
    expect(specialty, findsNothing);

    catalogue = [..._doctors, incoming, unlisted];
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(specialty, findsOneWidget);
    expect(
      find.descendant(of: specialty, matching: find.byType(Icon)),
      findsOneWidget,
    );
    final futureSpecialty = find.byKey(
      const ValueKey('specialty:travel medicine consultant'),
    );
    expect(
      tester
          .widget<V2Artwork>(
            find.descendant(
              of: futureSpecialty,
              matching: find.byType(V2Artwork),
            ),
          )
          .name,
      'specialty_general',
    );
    await tester.ensureVisible(specialty);
    await tester.tap(specialty);
    await tester.pumpAndSettle();
    expect(find.text('Dr. Radiology Example'), findsOneWidget);
    expect(find.text('Dr. Sara Example'), findsNothing);

    final persian = find.byKey(const ValueKey('fa'));
    await tester.ensureVisible(persian);
    await tester.tap(persian);
    await tester.pumpAndSettle();
    expect(find.text('Dr. Radiology Example'), findsNothing);
    expect(find.text('0 results'), findsOneWidget);

    await tester.tap(persian);
    await tester.ensureVisible(futureSpecialty);
    await tester.tap(futureSpecialty);
    await tester.pumpAndSettle();
    expect(find.text('Dr. Travel Example'), findsOneWidget);
    expect(find.text('Dr. Radiology Example'), findsNothing);
  });

  testWidgets(
    'discovery profile shortcut follows the signed-in profile photo',
    (tester) async {
      const patient = 'header-photo-patient';
      const uploadedPhoto =
          'http://127.0.0.1:9/storage/patient-avatars/test.jpg?v=2';
      String? photoUrl;
      final now = DateTime.now().toUtc();
      doctorFixtureBackend = (request) async {
        final payload = switch (request.url.path) {
          '/rest/v1/users' => {
            'uid': patient,
            'role': 'patient',
            'name': 'Photo Fixture',
            'phone': '+920000000000',
            'is_profile_completed': true,
            'profile_image': photoUrl,
            'wallet_balance': 500,
          },
          '/rest/v1/bookings' ||
          '/rest/v1/rpc/get_my_wallet_transactions' => [],
          '/functions/v1/public-doctors' => {'doctors': []},
          '/functions/v1/create-manual-wallet-top-up' => {'requests': []},
          '/auth/v1/logout' => null,
          _ => throw StateError(
            'Unexpected profile fixture request: ${request.url.path}',
          ),
        };
        return http.Response(
          payload == null ? '' : jsonEncode(payload),
          payload == null ? 204 : 200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      };
      final auth = Supabase.instance.client.auth;
      final claims = base64Url
          .encode(
            utf8.encode(
              jsonEncode({
                'sub': patient,
                'exp':
                    now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
                    1000,
              }),
            ),
          )
          .replaceAll('=', '');
      await auth.setInitialSession(
        jsonEncode({
          'access_token': 'e30.$claims.Zml4dHVyZQ',
          'refresh_token': 'fixture',
          'token_type': 'bearer',
          'user': {
            'id': patient,
            'aud': 'authenticated',
            'created_at': now.toIso8601String(),
          },
        }),
      );
      addTearDown(() async {
        await auth.signOut(scope: SignOutScope.local);
        doctorFixtureBackend = null;
      });
      FlutterSecureStorage.setMockInitialValues({});
      await tester.pumpWidget(const MaterialApp(home: PatientHomeScreen()));
      final header = find.byType(V2DiscoveryHeader);
      await _waitForFixture(tester, header);
      expect(tester.widget<V2DiscoveryHeader>(header).profileImage, isNull);
      expect(
        find.descendant(
          of: header,
          matching: find.byWidgetPredicate(
            (widget) => widget is V2Artwork && widget.name == 'profile',
          ),
        ),
        findsOneWidget,
      );

      photoUrl = uploadedPhoto;
      await tester.tap(find.bySemanticsLabel('My profile'));
      await _waitForFixture(tester, find.bySemanticsLabel('Profile photo'));
      await tester.tap(find.bySemanticsLabel('Back'));
      await _waitForFixture(tester, header);
      final image = tester.widget<V2DiscoveryHeader>(header).profileImage;
      expect(image, isA<CachedNetworkImageProvider>());
      expect((image as CachedNetworkImageProvider).url, uploadedPhoto);
      expect(
        find.descendant(of: header, matching: find.byType(V2Avatar)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      final disconnect = Supabase.instance.client.realtime.disconnect();
      await tester.pump(const Duration(seconds: 7));
      await disconnect;
    },
  );

  testWidgets('Persian discovery shows a doctor name and fee in RTL', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      V2LocalePreference.preferenceKey: 'fa',
    });
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final doctor = UserModel.fromMap({
      ..._doctors.first.toMap(),
      'name_fa': 'دکتر سارا نمونه',
    });
    await tester.pumpWidget(
      V2LocaleHost(
        child: MaterialApp(
          home: PatientHomeScreen(loadGuestCatalogue: () async => [doctor]),
        ),
      ),
    );
    final name = find.text('دکتر سارا نمونه');
    await _waitForFixture(tester, name);
    expect(Directionality.of(tester.element(name)), TextDirection.rtl);
    expect(find.text('Dr. Sara Example'), findsNothing);
    await tester.tap(name);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.descendant(of: find.byType(V2ChatHeader), matching: name),
      findsOneWidget,
    );
    expect(find.text('۱٬۵۰۰ روپیهٔ پاکستان'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'doctor profile docks use V2 controls in each consultation state',
    (tester) async {
      const patient = 'profile-dock-patient';
      const doctor = 'profile-dock-doctor';
      final now = DateTime.now().toUtc();
      final pakistanToday = now.add(const Duration(hours: 5));
      String dateOnly(DateTime date) => date.toIso8601String().split('T').first;
      Map<String, dynamic> booking(
        String id,
        String status, {
        String? followUp,
      }) => {
        'id': id,
        'doctor_id': doctor,
        'patient_id': patient,
        'status': status,
        'created_at': now
            .subtract(const Duration(minutes: 4))
            .toIso8601String(),
        'updated_at': now.toIso8601String(),
        if (followUp != null) 'follow_up_date': followUp,
      };
      var standard = <Map<String, dynamic>>[];
      var followUps = <Map<String, dynamic>>[];
      doctorFixtureBackend = (request) async {
        Object? payload = switch (request.url.path) {
          '/rest/v1/bookings' =>
            request.url.queryParameters['status'] == 'eq.completed'
                ? followUps
                : standard,
          '/rest/v1/rpc/consultation_server_now' => now.toIso8601String(),
          '/rest/v1/rpc/get_doctor_review_summary' => {'review_count': 0},
          '/rest/v1/rpc/get_doctor_reviews' || '/rest/v1/chat_rooms' => [],
          '/auth/v1/logout' => null,
          _ => throw StateError(
            'Unexpected profile fixture request: ${request.url.path}',
          ),
        };
        return http.Response(
          payload == null ? '' : jsonEncode(payload),
          payload == null ? 204 : 200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      };
      final auth = Supabase.instance.client.auth;
      final claims = base64Url
          .encode(
            utf8.encode(
              jsonEncode({
                'sub': patient,
                'exp':
                    now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
                    1000,
              }),
            ),
          )
          .replaceAll('=', '');
      await auth.setInitialSession(
        jsonEncode({
          'access_token': 'e30.$claims.Zml4dHVyZQ',
          'refresh_token': 'fixture',
          'token_type': 'bearer',
          'user': {
            'id': patient,
            'aud': 'authenticated',
            'created_at': now.toIso8601String(),
          },
        }),
      );
      addTearDown(() async {
        await auth.signOut(scope: SignOutScope.local);
        doctorFixtureBackend = null;
      });
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Future<Finder> openProfile({
        required String art,
        bool online = true,
        String locale = 'en',
        double width = 393,
      }) async {
        await tester.pumpWidget(const SizedBox.shrink());
        SharedPreferences.setMockInitialValues({
          V2LocalePreference.preferenceKey: locale,
        });
        tester.view.physicalSize = Size(width, 700);
        await tester.pumpWidget(
          V2LocaleHost(
            child: MaterialApp(
              home: DoctorDetailsScreen(
                doctor: UserModel(
                  uid: doctor,
                  role: UserRole.doctor,
                  name: 'Dr. Profile Example',
                  isAvailable: online,
                ),
              ),
            ),
          ),
        );
        final dock = find.byWidgetPredicate(
          (widget) => widget is V2Artwork && widget.name == art,
        );
        await _waitForFixture(tester, dock);
        final bottom = find.byWidget(
          tester.widget<Scaffold>(find.byType(Scaffold)).bottomNavigationBar!,
        );
        expect(find.descendant(of: bottom, matching: dock), findsOneWidget);
        expect(tester.takeException(), isNull);
        return bottom;
      }

      standard = [booking('pending', 'pending')];
      var dock = await openProfile(art: 'pending_schedule');
      expect(
        find.descendant(of: dock, matching: find.text('Request sent')),
        findsOneWidget,
      );
      await _waitForFixture(tester, find.textContaining('Cancel in'));
      expect(find.bySemanticsLabel('Cancel request'), findsNothing);

      standard = [booking('accepted', 'accepted')];
      await openProfile(art: 'doctors');
      var message = tester.widget<V2PrimaryButton>(
        find.widgetWithText(V2PrimaryButton, 'Message'),
      );
      expect(message.onPressed, isNotNull);
      expect(message.fill, V2Colors.field);

      standard = [booking('started', 'inProgress')];
      dock = await openProfile(art: 'video');
      expect(
        find.descendant(of: dock, matching: find.text('In progress')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dock,
          matching: find.byWidgetPredicate(
            (widget) => widget is V2Artwork && widget.name == 'connected_chat',
          ),
        ),
        findsOneWidget,
      );

      standard = [];
      followUps = [
        booking(
          'future-follow-up',
          'completed',
          followUp: dateOnly(pakistanToday.add(const Duration(days: 2))),
        ),
      ];
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openProfile(
        art: 'profile_history',
        online: false,
        locale: 'fa',
        width: 320,
      );
      final farsi = V2Strings.forLocale(const Locale('fa'));
      expect(find.text(farsi['followUpLocked']), findsOneWidget);
      expect(
        tester
            .widget<V2PrimaryButton>(
              find.widgetWithText(V2PrimaryButton, farsi['doctorOffline']),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<V2PrimaryButton>(
              find.widgetWithText(V2PrimaryButton, farsi['openConversation']),
            )
            .onPressed,
        isNotNull,
      );

      tester.platformDispatcher.clearTextScaleFactorTestValue();
      followUps = [
        booking(
          'open-follow-up',
          'completed',
          followUp: dateOnly(pakistanToday),
        ),
      ];
      standard = [booking('paid', 'inProgress')];
      await openProfile(art: 'profile_history', width: 320);
      expect(find.text('Open now'), findsOneWidget);
      message = tester.widget<V2PrimaryButton>(
        find.widgetWithText(V2PrimaryButton, 'Message'),
      );
      final view = tester.widget<V2PrimaryButton>(
        find.widgetWithText(V2PrimaryButton, 'View consultation'),
      );
      expect(message.onPressed, isNotNull);
      expect(view.onPressed, isNotNull);
      expect(view.fill, V2Colors.brand);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      final disconnect = Supabase.instance.client.realtime.disconnect();
      await tester.pump(const Duration(seconds: 7));
      await disconnect;
    },
  );

  testWidgets('doctor verification is an unobstructed V2 form', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: DoctorDocumentScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Verify your profile'), findsOneWidget);
    expect(find.byType(V2AccountBar), findsNothing);
    expect(find.byType(AuthCustomerCareButton), findsNothing);
    expect(find.text('Select all the languages you speak.'), findsOneWidget);
    final language = find.bySemanticsLabel('بلوچی');
    await tester.ensureVisible(language);
    await tester.tap(language);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(language).flagsCollection.isSelected,
      ui.Tristate.isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('verification keeps the form on failure and completes on retry', (
    tester,
  ) async {
    const doctorId = 'verification-fixture';
    final now = DateTime.now().toUtc();
    final claims = base64Url
        .encode(
          utf8.encode(
            jsonEncode({
              'sub': doctorId,
              'exp':
                  now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
                  1000,
            }),
          ),
        )
        .replaceAll('=', '');
    final auth = Supabase.instance.client.auth;
    final calls = <String>[];
    var backendAvailable = false;
    String? licenceObject;
    doctorFixtureBackend = (request) async {
      final path = request.url.path;
      http.Response respond(int status, [Object? payload]) => http.Response(
        payload == null ? '' : jsonEncode(payload),
        status,
        headers: {'content-type': 'application/json'},
        request: request,
      );

      if (path == '/auth/v1/logout') return respond(204);
      if (path == '/rest/v1/doctor_spoken_language_preferences') {
        calls.add('languages ${request.method}');
        if (!backendAvailable) {
          return respond(404, {'code': 'PGRST205', 'message': 'Missing table'});
        }
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'doctor_id': doctorId,
          'language_codes': ['en'],
          'source': 'doctor_selected',
        });
        return respond(201);
      }
      const objectPath = '/storage/v1/object/';
      if (path.startsWith('${objectPath}doctor-avatars/$doctorId/')) {
        expect(request.method, 'POST');
        calls.add('photo');
        return respond(200, {'Key': path.substring(objectPath.length)});
      }
      const licencePath = '${objectPath}doctor-documents/';
      if (path.startsWith('$licencePath$doctorId/')) {
        expect(request.method, 'POST');
        calls.add('licence');
        licenceObject = path.substring(licencePath.length);
        return respond(200, {'Key': path.substring(objectPath.length)});
      }
      if (path == '/rest/v1/users') {
        expect(request.method, 'PATCH');
        expect(request.url.queryParameters['uid'], 'eq.$doctorId');
        final profile = jsonDecode(request.body) as Map<String, dynamic>;
        expect(profile['name'], 'Dr. Verification Fixture');
        expect(
          profile['profile_image'],
          contains('/doctor-avatars/$doctorId/'),
        );
        expect(profile['doctor_documents'], [licenceObject]);
        expect(profile['is_doctor_verified'], false);
        expect(profile['is_profile_completed'], false);
        calls.add('pending profile');
        return respond(204);
      }
      throw StateError('Unexpected verification fixture request: $path');
    };
    addTearDown(() async {
      await auth.signOut(scope: SignOutScope.local);
      doctorFixtureBackend = null;
    });
    await auth.setInitialSession(
      jsonEncode({
        'access_token': 'eyJhbGciOiJub25lIn0.$claims.Zml4dHVyZQ',
        'refresh_token': 'fixture',
        'token_type': 'bearer',
        'user': {
          'id': doctorId,
          'aud': 'authenticated',
          'created_at': now.toIso8601String(),
        },
      }),
    );

    final messenger = tester.binding.defaultBinaryMessenger;
    final photo = File('tool/v2/fixtures/monitor.png').absolute.path;
    final directory = Directory.systemTemp.createTempSync('verification-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final licence = File('${directory.path}/fixture-licence.pdf')
      ..writeAsStringSync('%PDF-1.4\n% Isolated verification upload fixture');
    final cropper = ImageCropperPlatform.instance;
    ImageCropperPlatform.instance = _VerificationPhotoCropper();
    addTearDown(() => ImageCropperPlatform.instance = cropper);
    final pickerResults = {
      'plugins.flutter.io/image_picker': photo,
      'plugins.flutter.io/file_selector': [licence.path.replaceAll('\\', '/')],
    };
    for (final entry in pickerResults.entries) {
      final channel = MethodChannel(entry.key);
      messenger.setMockMethodCallHandler(channel, (_) async => entry.value);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    await tester.pumpWidget(const MaterialApp(home: DoctorDocumentScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dr. Verification Fixture');
    final language = find.bySemanticsLabel('English');
    for (final control in [
      find.text('Add photo'),
      language,
      find.text('Upload medical licence'),
    ]) {
      await tester.ensureVisible(control);
      await tester.tap(control);
      await tester.pumpAndSettle();
    }

    final submit = find.widgetWithText(
      V2PrimaryButton,
      'Submit for verification',
    );
    for (var attempt = 0; attempt < 2; attempt++) {
      expect(tester.widget<V2PrimaryButton>(submit).onPressed, isNotNull);
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(
        find.textContaining('Verification is temporarily unavailable.'),
        findsOneWidget,
      );
      expect(find.text('Dr. Verification Fixture'), findsOneWidget);
      expect(find.text('Change photo'), findsOneWidget);
      expect(find.text('Change medical licence'), findsOneWidget);
      expect(
        tester.getSemantics(language).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );
    }
    expect(calls, ['languages GET', 'languages POST', 'languages POST']);

    backendAvailable = true;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    final receipt = find.text('Your documents were received.');
    // Multipart uploads read files asynchronously outside the widget clock.
    await tester.runAsync(() async {
      for (
        var attempt = 0;
        attempt < 80 && !calls.contains('pending profile');
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(calls, [
      'languages GET',
      'languages POST',
      'languages POST',
      'languages POST',
      'photo',
      'licence',
      'pending profile',
    ]);
    expect(find.text('Verification pending'), findsOneWidget);
    expect(receipt, findsOneWidget);
  });

  testWidgets('doctor profile saves local qualifications and omits intros', (
    tester,
  ) async {
    const id = 'profile-fixture';
    final auth = Supabase.instance.client.auth;
    final expires = DateTime.now().add(const Duration(hours: 1));
    final claims = base64Url
        .encode(
          utf8.encode(
            jsonEncode({
              'sub': id,
              'exp': expires.millisecondsSinceEpoch ~/ 1000,
            }),
          ),
        )
        .replaceAll('=', '');
    await auth.setInitialSession(
      jsonEncode({
        'access_token': 'e30.$claims.Zml4dHVyZQ',
        'refresh_token': 'fixture',
        'token_type': 'bearer',
        'user': {
          'id': id,
          'aud': 'authenticated',
          'created_at': '2026-12-03T00:00:00Z',
        },
      }),
    );
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await auth.signOut(scope: SignOutScope.local);
      doctorFixtureBackend = null;
    });

    const photo = 'http://127.0.0.1:9/profile-photo.png';
    const provider = CachedNetworkImageProvider(photo);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(V2Colors.neutral, BlendMode.src);
    final picture = recorder.endRecording();
    final avatar = picture.toImageSync(1, 1);
    picture.dispose();
    final cache = PaintingBinding.instance.imageCache;
    cache.putIfAbsent(
      provider,
      () =>
          OneFrameImageStreamCompleter(Future.value(ImageInfo(image: avatar))),
    );
    addTearDown(() => cache.evict(provider));

    final profile = <String, dynamic>{
      'uid': id,
      'name': 'Dr. Profile Fixture',
      'role': 'doctor',
      'profile_image': photo,
      'specialization': 'Cardiologist',
      'title': 'MBBS',
      'experience_years': 12,
      'gender': 'female',
      'is_doctor_verified': true,
      'is_profile_completed': false,
    };
    final profileWrites = <Map<String, dynamic>>[];
    doctorFixtureBackend = (request) async {
      http.Response respond(int status, [Object? data]) => http.Response(
        data == null ? '' : jsonEncode(data),
        status,
        headers: {'content-type': 'application/json'},
        request: request,
      );
      switch (request.url.path) {
        case '/auth/v1/logout':
          return respond(204);
        case '/rest/v1/doctor_spoken_language_preferences':
          expect(request.method, 'GET');
          return respond(200, [
            {
              'language_codes': ['en', 'ur', 'bal'],
            },
          ]);
        case '/rest/v1/users':
          expect(request.url.queryParameters['uid'], 'eq.$id');
          if (request.method == 'GET') return respond(200, profile);
          expect(request.method, 'PATCH');
          final updates = jsonDecode(request.body) as Map<String, dynamic>;
          profileWrites.add(updates);
          profile.addAll(updates);
          return respond(204);
        default:
          fail(
            'Unexpected doctor profile fixture request: ${request.url.path}',
          );
      }
    };

    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    for (final legacyIntro in [null, 'fixture-intro.m4a']) {
      final persian = legacyIntro != null;
      final locale = Locale(persian ? 'fa' : 'en');
      final strings = V2Strings.forLocale(locale);
      SharedPreferences.setMockInitialValues({
        V2LocalePreference.preferenceKey: locale.languageCode,
      });
      profile['name_fa'] = null;
      profile['intro_video_url'] = legacyIntro;
      profile['consultation_fee'] = legacyIntro == null ? null : 1200;
      profile['is_profile_completed'] = legacyIntro != null;
      profileWrites.clear();
      await tester.pumpWidget(
        ScreenUtilInit(
          key: ValueKey(legacyIntro),
          designSize: const Size(375, 812),
          builder: (_, _) => const V2LocaleHost(
            child: MaterialApp(home: DoctorProfileScreen()),
          ),
        ),
      );
      await _waitForFixture(tester, find.text('Dr. Profile Fixture'));
      expect(find.text('Intro video'), findsNothing);
      await tester.tap(
        legacyIntro == null
            ? find.text(strings['completeProfile'])
            : find.bySemanticsLabel(strings['doctorEditProfile']),
      );
      final languages = find.text(strings['spokenLanguages']);
      await _waitForFixture(tester, languages);
      await tester.pumpAndSettle();
      await tester.ensureVisible(languages);
      expect(languages, findsOneWidget);
      expect(find.text('Introduction'), findsNothing);
      expect(find.text('Intro video'), findsNothing);
      expect(find.text('Intro audio'), findsNothing);

      final title = find.text(persian ? 'MD' : 'MBBS');
      await tester.ensureVisible(title);
      await tester.tap(title);
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      Finder sheetText(String value) =>
          find.descendant(of: sheet, matching: find.text(value));
      final search = find.descendant(
        of: sheet,
        matching: find.byType(TextField),
      );
      if (persian) {
        expect(sheetText('دکتری حرفه‌ای پزشکی (پزشکی عمومی)'), findsOneWidget);
        await tester.enterText(search, 'دانشنامه فوق تخصصي');
        await tester.pumpAndSettle();
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        tester.view.viewInsets = const FakeViewPadding(bottom: 245);
        for (final width in [320.0, 360.0, 393.0, 412.0, 480.0, 600.0]) {
          tester.view.physicalSize = Size(width, 720);
          await tester.pumpAndSettle();
          final result = sheetText('دانشنامه فوق‌تخصصی');
          await tester.ensureVisible(result);
          await tester.pumpAndSettle();
          expect(result.hitTestable(), findsOneWidget);
          expect(sheetText(strings['done']).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull, reason: 'Width $width');
        }
        tester.view.physicalSize = const Size(393, 852);
        tester.view.resetViewInsets();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
        await tester.pumpAndSettle();
        await tester.tap(sheetText('دانشنامه فوق‌تخصصی'));
      } else {
        expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Pakistan'))
              .selected,
          isTrue,
        );
        await tester.tap(sheetText('MBBS'));
        await tester.tap(sheetText('Iran'));
        await tester.pumpAndSettle();
        await tester.enterText(search, 'M.D.');
        await tester.pumpAndSettle();
        await tester.tap(sheetText('Doctor of Medicine'));
      }
      await tester.pumpAndSettle();
      await tester.tap(sheetText(strings['done']));
      await tester.pumpAndSettle();

      if (persian) {
        final persianName = find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.hintText == strings['doctorPersianNameHint'],
        );
        await tester.ensureVisible(persianName);
        await tester.enterText(persianName, 'دکتر سارا نمونه');
      }
      final fee = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == (persian ? '۱۵۰۰' : '1500'),
      );
      await tester.ensureVisible(fee);
      await tester.enterText(fee, persian ? '۱۵۰۰٫۵۰' : '1500');
      await tester.tap(find.text(strings['saveChanges']));
      await _waitForFixture(tester, find.text(strings['doctorProfileUpdated']));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings['done']));
      await _waitForFixture(
        tester,
        find.text(strings['doctorProfileComplete']),
      );
      expect(profileWrites, hasLength(2));
      expect(
        profileWrites.first,
        containsPair('title', persian ? 'MD, Subspecialty Certificate' : 'MD'),
      );
      expect(
        profileWrites.first,
        containsPair('consultation_fee', persian ? 1500.5 : 1500),
      );
      if (persian) {
        expect(profileWrites.first, containsPair('name_fa', 'دکتر سارا نمونه'));
        await tester.pump(const Duration(milliseconds: 400));
        final profileName = find.descendant(
          of: find.byType(DoctorProfileScreen),
          matching: find.text('دکتر سارا نمونه'),
        );
        expect(profileName, findsOneWidget);
      }
      expect(profileWrites.last, containsPair('is_profile_completed', true));
      expect(
        profileWrites.any((write) => write.containsKey('intro_video_url')),
        isFalse,
      );
      expect(profile['intro_video_url'], legacyIntro);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('doctor availability and request actions keep their behavior', (
    tester,
  ) async {
    const doctor = 'appointment-doctor';
    const patient = 'appointment-patient';
    const patientName = 'Sample patient with a long display name';
    const requestedAt = '2026-12-03T08:00:00Z';
    final booking = <String, dynamic>{
      'id': 'sample-request',
      'doctor_id': doctor,
      'patient_id': patient,
      'status': 'pending',
      'consultation_fee': 1250,
      'created_at': requestedAt,
    };
    final closedBooking = <String, dynamic>{
      ...booking,
      'id': 'completed-fixture',
      'status': 'completed',
      'completed_at': DateTime.now().toUtc().toIso8601String(),
    };
    var acceptanceCount = 0;
    var declineCount = 0;
    doctorFixtureBackend = (request) async {
      http.Response respond(Object? data, [int status = 200]) => http.Response(
        data == null ? '' : jsonEncode(data),
        status,
        headers: {'content-type': 'application/json'},
        request: request,
      );
      switch (request.url.path) {
        case '/auth/v1/logout':
          return respond(null, 204);
        case '/rest/v1/bookings':
          expect(request.url.queryParameters['doctor_id'], 'eq.$doctor');
          if (request.method == 'PATCH') {
            expect(request.url.queryParameters['status'], 'eq.pending');
            expect(request.url.queryParameters['id'], 'eq.sample-request');
            final update = jsonDecode(request.body) as Map<String, dynamic>;
            expect(update['status'], 'inProgress');
            booking.addAll(update);
            acceptanceCount++;
          }
          return respond([booking, closedBooking]);
        case '/rest/v1/rpc/consultation_profiles':
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'p_user_ids': [patient]});
          return respond([
            {'uid': patient, 'role': 'patient', 'name': patientName},
          ]);
        case '/rest/v1/consultation_ratings':
        case '/rest/v1/chat_rooms':
          return respond([]);
        case '/functions/v1/send-booking-status-notification':
          return respond({'ok': true});
        case '/rest/v1/rpc/cancel_booking_as_doctor':
          declineCount++;
          return respond(null, 204);
        default:
          fail(
            'Unexpected doctor appointments fixture request: ${request.url.path}',
          );
      }
    };

    final auth = Supabase.instance.client.auth;
    final expires = DateTime.now().add(const Duration(hours: 1));
    final claims = base64Url
        .encode(
          utf8.encode(
            jsonEncode({
              'sub': doctor,
              'exp': expires.millisecondsSinceEpoch ~/ 1000,
            }),
          ),
        )
        .replaceAll('=', '');
    await auth.setInitialSession(
      jsonEncode({
        'access_token': 'e30.$claims.Zml4dHVyZQ',
        'refresh_token': 'fixture',
        'token_type': 'bearer',
        'user': {
          'id': doctor,
          'aud': 'authenticated',
          'created_at': requestedAt,
        },
      }),
    );
    addTearDown(() async {
      await auth.signOut(scope: SignOutScope.local);
      doctorFixtureBackend = null;
    });
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final online = ValueNotifier(false);
    addTearDown(online.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: online,
          builder: (_, value, _) => DoctorAppointmentsScreen(
            homeOnly: true,
            isOnline: value,
            onAvailabilityChanged: (value) => online.value = value,
          ),
        ),
      ),
    );
    await _waitForFixture(tester, find.text('New request'));
    expect(tester.getSize(find.byType(V2Wordmark)).width, 100);
    expect(find.text(patientName), findsOneWidget);
    expect(find.text('Rs. 1,250'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Offline'));
    await tester.pump();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Online'))
          .flagsCollection
          .isToggled,
      ui.Tristate.isTrue,
    );

    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(find.text('Decline request?'), findsOneWidget);
    await tester.tap(find.text('Keep request'));
    await tester.pumpAndSettle();
    expect(declineCount, 0);
    await tester.tap(find.text('Accept'));
    await _waitForFixture(tester, find.text('In progress'));
    expect(acceptanceCount, 1);
    expect(find.text('Accept'), findsNothing);
    expect(find.bySemanticsLabel('Message'), findsOneWidget);
    await tester.pumpWidget(
      const MaterialApp(home: DoctorAppointmentsScreen(historyOnly: true)),
    );
    final historyCard = find.byType(V2ConsultationHistoryCard);
    await _waitForFixture(tester, historyCard);
    expect(
      find.descendant(of: historyCard, matching: find.text('Completed')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: historyCard, matching: find.text(patientName)),
    );
    await _waitForFixture(tester, find.text('Consultation fee'));
    expect(find.bySemanticsLabel('View chat'), findsOneWidget);
    expect(
      tester
          .widgetList<V2Artwork>(
            find.descendant(of: historyCard, matching: find.byType(V2Artwork)),
          )
          .map((artwork) => artwork.name),
      containsAll(['profile', 'country_expand', 'connected_chat']),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final disconnect = Supabase.instance.client.realtime.disconnect();
    await tester.pump(const Duration(seconds: 7));
    await disconnect;
  });

  testWidgets(
    'long doctor names keep their verification badge beside the text',
    (tester) async {
      const shortName = 'Dr. Sara Example';
      const longName = 'Dr. Sara Alexandra Gabriela Example';
      for (final direction in TextDirection.values) {
        for (final width in [320.0, 393.0, 480.0]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Directionality(
                  textDirection: direction,
                  child: SizedBox(
                    width: width - 48,
                    child: Column(
                      children: [
                        for (final name in [shortName, longName])
                          V2DoctorTile(
                            name: name,
                            specialty: 'Cardiologist',
                            photoLabel: 'Portrait of $name',
                            verifiedLabel: 'Verified doctor',
                            available: true,
                            verified: true,
                            onOpen: () {},
                            onPhoto: () {},
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          final rows = find.byType(V2DoctorTile);
          for (final (index, name) in [shortName, longName].indexed) {
            final text = find.text(name);
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            );
            expect(paragraph.didExceedMaxLines, index == 1);
            final badge = find.descendant(
              of: rows.at(index),
              matching: find.byType(V2VerificationBadge),
            );
            final nameBounds = tester.getRect(text);
            final badgeBounds = tester.getRect(badge);
            final gap = direction == TextDirection.ltr
                ? badgeBounds.left - nameBounds.right
                : nameBounds.left - badgeBounds.right;
            expect(gap, closeTo(4, .1));
            expect(
              nameBounds.width + gap + badgeBounds.width,
              lessThanOrEqualTo(168),
            );
          }
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets('real guest route searches and opens a distinct portrait', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 53, bottom: 32);
    tester.view.viewPadding = const FakeViewPadding(top: 53, bottom: 32);
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: PatientHomeScreen(loadGuestCatalogue: () async => _doctors),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(V2DoctorTile), findsNWidgets(2));
    final searchIcon = tester.widget<V2Artwork>(
      find.byWidgetPredicate(
        (widget) => widget is V2Artwork && widget.name == 'discovery_search',
      ),
    );
    expect(searchIcon.tint, V2Colors.ink);
    expect(searchIcon.width, 20);
    await _capture(tester, key, 'discovery');
    await tester.tap(find.bySemanticsLabel('Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('Log in to view your wallet'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsNothing);
    expect(find.bySemanticsLabel('Store'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Log in'));
    await tester.pumpAndSettle();
    expect(find.byType(V2AuthSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(V2AuthSheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Doctors'));
    await tester.pumpAndSettle();
    final searchSurface = find.byKey(const ValueKey('v2-search-surface'));
    final collapsed = tester.getRect(searchSurface);
    await tester.tap(find.bySemanticsLabel('Search...'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    final opening = tester.getRect(searchSurface);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    final expanded = tester.getRect(searchSurface);
    expect(opening.left, lessThan(collapsed.left));
    expect(opening.left, greaterThan(expanded.left));
    expect(expanded.right, collapsed.right);
    expect(opening.right, collapsed.right);
    await _capture(tester, key, 'search');
    await tester.enterText(find.byType(TextField), 'cArDiO');
    await tester.tap(find.byKey(const ValueKey('fa')));
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bal')));
    await tester.pumpAndSettle();
    expect(find.text('0 results'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('all')));
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.getRect(searchSurface).left, closeTo(opening.left, .1));
    await tester.pumpAndSettle();
    expect(tester.getRect(searchSurface), collapsed);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.bySemanticsLabel('Doctor portrait Dr. Sara Example'));
    await tester.pumpAndSettle();
    expect(find.byType(V2PortraitPreview), findsOneWidget);
    expect(find.text('Rs. 1,500'), findsOneWidget);
    final years = find.text('12 years');
    expect(years, findsOneWidget);
    expect(tester.widget<Text>(years).maxLines, 1);
    expect(tester.widget<Text>(years).softWrap, isFalse);
    expect(
      tester.getTopLeft(find.byType(V2PortraitPreview)).dy,
      closeTo(200, 1),
    );
    await _capture(tester, key, 'portrait');
    await tester.tapAt(const Offset(10, 120));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Store'));
    await tester.pumpAndSettle();
    expect(find.text('Coming soon to your doorstep.'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsNothing);
    expect(find.text('Medicines & cosmetics'), findsOneWidget);
    expect(find.widgetWithText(V2Tap, 'Get launch updates'), findsOneWidget);
    await _capture(tester, key, 'medicines');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Store saves, reloads and withdraws interest for the signed-in patient',
    (tester) async {
      const patient = 'medicines-interest-fixture';
      const locale = Locale('fa');
      final strings = V2Strings.forLocale(locale);
      SharedPreferences.setMockInitialValues({
        V2LocalePreference.preferenceKey: locale.languageCode,
      });
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auth = Supabase.instance.client.auth;
      final claims = base64Url
          .encode(
            utf8.encode(
              jsonEncode({
                'sub': patient,
                'exp':
                    DateTime.now()
                        .add(const Duration(hours: 1))
                        .millisecondsSinceEpoch ~/
                    1000,
              }),
            ),
          )
          .replaceAll('=', '');
      await auth.setInitialSession(
        jsonEncode({
          'access_token': 'e30.$claims.Zml4dHVyZQ',
          'refresh_token': 'fixture',
          'token_type': 'bearer',
          'user': {
            'id': patient,
            'aud': 'authenticated',
            'created_at': '2026-12-04T00:00:00Z',
          },
        }),
      );
      addTearDown(() async {
        await auth.signOut(scope: SignOutScope.local);
        doctorFixtureBackend = null;
        SharedPreferences.setMockInitialValues({});
      });

      var unavailable = true;
      Map<String, dynamic>? saved;
      doctorFixtureBackend = (request) async {
        http.Response respond(int status, [Object? data]) => http.Response(
          data == null ? '' : jsonEncode(data),
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
        if (request.url.path == '/auth/v1/logout') return respond(204);
        if (request.method == 'GET') {
          expect(request.url.path, '/rest/v1/medicines_delivery_interest');
          expect(request.url.queryParameters['patient_id'], 'eq.$patient');
          return respond(200, [if (saved != null) saved]);
        }
        expect(request.method, 'POST');
        if (request.url.path.endsWith('/withdraw_store_interest')) {
          saved!['store_withdrawn_at'] = '2026-12-04T00:02:00Z';
          return respond(204);
        }
        expect(request.url.path, '/rest/v1/rpc/save_store_interest');
        if (unavailable)
          return respond(503, {'message': 'Fixture is unavailable'});
        final form = jsonDecode(request.body) as Map<String, dynamic>;
        expect(form.keys, unorderedEquals(['p_city', 'p_categories']));
        saved = {
          'display_city': form['p_city'],
          'store_categories': form['p_categories'],
          'store_consented_at': '2026-12-04T00:01:00Z',
          'store_withdrawn_at': null,
        };
        return respond(204);
      };

      await tester.pumpWidget(
        V2LocaleHost(
          child: MaterialApp(
            home: V2Localized(
              child: Scaffold(
                body: StoreScreen(
                  patientId: patient,
                  onLogin: () => fail('This is the authenticated patient.'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(strings['storeComingSoon']), findsOneWidget);
      Finder button(String key) => find.widgetWithText(V2Tap, strings[key]);
      await tester.ensureVisible(button('medicinesInterestAction'));
      await tester.tap(button('medicinesInterestAction'));
      await tester.pumpAndSettle();
      final submit = find.descendant(
        of: find.byType(V2SheetSurface),
        matching: button('medicinesInterestSubmit'),
      );
      expect(tester.widget<V2Tap>(submit).onTap, isNull);
      await tester.tap(
        find.widgetWithText(FilterChip, strings['storeSkincare']),
      );
      await tester.tap(
        find.widgetWithText(FilterChip, strings['storeMotherAndBaby']),
      );
      final city = find.byType(TextField);
      tester.view.viewInsets = const FakeViewPadding(bottom: 235);
      await tester.enterText(city, '  زاهدان  ');
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text(strings['medicinesInterestSaveError']), findsOneWidget);
      expect(saved, isNull);
      expect(tester.widget<TextField>(city).controller!.text, '  زاهدان  ');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      unavailable = false;
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(saved, {
        'display_city': 'زاهدان',
        'store_categories': ['skincare', 'mother_and_baby'],
        'store_consented_at': '2026-12-04T00:01:00Z',
        'store_withdrawn_at': null,
      });
      expect(find.text(strings['storeInterestConfirmed']), findsOneWidget);
      expect(find.text('زاهدان'), findsOneWidget);
      await tester.ensureVisible(button('done'));
      await tester.tap(button('done'));
      await tester.pumpAndSettle();
      expect(find.text(strings['medicinesInterestSaved']), findsOneWidget);
      await tester.tap(button('medicinesInterestEdit'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(city).controller!.text, 'زاهدان');
      expect(
        tester
            .widget<FilterChip>(
              find.widgetWithText(FilterChip, strings['storeMotherAndBaby']),
            )
            .selected,
        isTrue,
      );
      final withdraw = find.widgetWithText(
        TextButton,
        strings['storeInterestWithdraw'],
      );
      await tester.ensureVisible(withdraw);
      await tester.tap(withdraw);
      await tester.pumpAndSettle();
      expect(saved!['store_withdrawn_at'], isNotNull);
      expect(button('medicinesInterestAction'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search explains an older directory without language data', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        home: PatientHomeScreen(
          loadGuestCatalogue: () async => [
            UserModel.fromMap({
              'uid': 'synthetic-legacy',
              'name': 'Dr. Example',
              'role': 'doctor',
              'is_available': true,
            }),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Search...'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fa')));
    await tester.pumpAndSettle();
    expect(find.text('0 results'), findsOneWidget);
    expect(
      find.text(
        'Spoken-language information is unavailable for this directory.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('all')));
    await tester.pumpAndSettle();
    expect(find.text('Dr. Example'), findsOneWidget);
  });

  testWidgets('startup reveals only the resolved destination', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var resolutions = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          loadDestination: (_) async {
            resolutions++;
            return const Scaffold(body: Text('Resolved doctor destination'));
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(V2SplashReveal), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();
    expect(find.text('Resolved doctor destination'), findsOneWidget);
    expect(find.byType(V2DiscoveryHeader), findsNothing);
    expect(resolutions, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('startup reveals Doctors once guest readiness completes', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final readiness = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(home: SplashScreen(initialize: () => readiness.future)),
    );
    expect(find.byType(V2SplashReveal), findsNothing);
    readiness.complete();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(V2SplashReveal), findsOneWidget);
    expect(find.byType(PatientHomeScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    final disconnect = Supabase.instance.client.realtime.disconnect();
    await tester.pump(const Duration(seconds: 10));
    await disconnect;
  });

  testWidgets(
    'startup waits for readiness and respects reduced motion on resume',
    (tester) async {
      final initialization = Completer<void>();
      final destination = Completer<Widget>();
      var resolutions = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: SplashScreen(
            initialize: () => initialization.future,
            loadDestination: (_) {
              resolutions++;
              return destination.future;
            },
          ),
        ),
      );
      final frame = find.byType(V2SplashFrame);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.widget<V2SplashFrame>(frame).progress, 0);
      expect(find.byType(V2DiscoveryHeader), findsNothing);
      expect(resolutions, 0);
      initialization.complete();
      await tester.idle();
      expect(resolutions, 1);
      expect(tester.widget<V2SplashFrame>(frame).progress, 0);
      destination.complete(const Scaffold(body: Text('Resolved onboarding')));
      await tester.idle();
      await tester.pump();
      expect(tester.widget<V2SplashFrame>(frame).progress, 1);
      expect(find.text('Resolved onboarding'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tester.widget<V2SplashFrame>(frame).progress, 1);
      expect(resolutions, 1);
    },
  );

  testWidgets(
    'integrated discovery, search and Medicines fit six widths and three locales',
    (tester) async {
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const searches = {'en': 'Search...', 'fa': 'جست‌وجو...', 'ur': 'تلاش...'};
      for (final (width, height, dpr) in const [
        (320.0, 640.0, 1.0),
        (360.0, 802.0, 2.0),
        (393.0, 852.0, 2.75),
        (412.0, 915.0, 3.0),
        (480.0, 914.0, 2.0),
        (640.0, 520.0, 1.5),
      ]) {
        for (final code in searches.keys) {
          await tester.pumpWidget(const SizedBox.shrink());
          SharedPreferences.setMockInitialValues({
            V2LocalePreference.preferenceKey: code,
          });
          tester.view.devicePixelRatio = dpr;
          tester.view.physicalSize = Size(width, height) * dpr;
          tester.view.padding = FakeViewPadding(
            top: 24 * dpr,
            bottom: 12 * dpr,
          );
          tester.view.viewPadding = tester.view.padding;
          tester.view.viewInsets = const FakeViewPadding();
          tester.platformDispatcher.textScaleFactorTestValue = code == 'en'
              ? 1
              : 1.5;
          await tester.pumpWidget(
            V2LocaleHost(
              child: MaterialApp(
                home: PatientHomeScreen(
                  loadGuestCatalogue: () async => _doctors,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${width}dp/$code discovery',
          );
          await tester.tap(find.bySemanticsLabel(searches[code]!));
          tester.view.padding = FakeViewPadding(top: 24 * dpr);
          tester.view.viewInsets = FakeViewPadding(bottom: 205 * dpr);
          await tester.pumpAndSettle();
          expect(find.byType(V2SearchField), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: '${width}dp/$code search',
          );
          final strings = V2Strings.of(
            tester.element(find.byType(V2SearchField)),
          );
          await tester.tap(find.bySemanticsLabel(strings['back']));
          tester.view.padding = tester.view.viewPadding;
          tester.view.viewInsets = const FakeViewPadding();
          await tester.pumpAndSettle();
          await tester.tap(find.bySemanticsLabel(strings['storeNav']));
          await tester.pumpAndSettle();
          expect(find.text(strings['storeComingSoon']), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: '${width}dp/$code Medicines',
          );
        }
      }
    },
  );

  testWidgets(
    'profile language changes the adopted route and preserves the legacy locale',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        V2LocaleHost(
          child: MaterialApp(
            home: PatientHomeScreen(loadGuestCatalogue: () async => _doctors),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scaffold = tester.element(find.byType(Scaffold).first);
      final legacyLocale = Localizations.localeOf(scaffold);
      await tester.tap(find.bySemanticsLabel('My profile'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(V2AccountBar),
          matching: find.byIcon(Icons.language_rounded),
        ),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('App language'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(v2DisplayLanguageNames['fa']!));
      await tester.tap(find.text('Use this language'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(V2LocalePreference.preferenceKey), 'fa');
      final translatedTitle = find.text('پروفایل من');
      expect(translatedTitle, findsOneWidget);
      expect(
        Directionality.of(tester.element(translatedTitle)),
        TextDirection.rtl,
      );
      expect(Localizations.localeOf(scaffold), legacyLocale);
      expect(Directionality.of(scaffold), TextDirection.ltr);
    },
  );

  testWidgets('attachment choices preserve each picker callback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final picked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomSheet: V2Localized(
            child: V2AttachmentSheet(
              onCamera: () => picked.add('camera'),
              onGallery: () => picked.add('gallery'),
              onDocument: () => picked.add('document'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in ['Camera', 'Gallery', 'Document']) {
      await tester.tap(find.bySemanticsLabel(label));
    }
    expect(picked, ['camera', 'gallery', 'document']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'document receipt dismisses to review without opening doctor tools',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 53, bottom: 32);
      tester.view.viewPadding = tester.view.padding;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: DoctorVerificationPendingScreen(showSubmissionReceipt: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your documents were received.'), findsOneWidget);
      expect(find.text('Application under review'), findsNothing);
      await _capture(tester, boundary, 'verification-receipt');
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Application under review'), findsOneWidget);
      expect(find.text('Doctor tools open after approval.'), findsOneWidget);
      expect(find.bySemanticsLabel('Done'), findsNothing);
      expect(tester.takeException(), isNull);
      await _capture(tester, boundary, 'verification-review');
    },
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (_evidence.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await Directory(_evidence).create(recursive: true);
      await File(
        '$_evidence/$name.png',
      ).writeAsBytes(bytes.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

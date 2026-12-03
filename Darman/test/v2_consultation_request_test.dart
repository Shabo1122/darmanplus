import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_consultation_request_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'request-widget-fixture',
      httpClient: MockClient((request) {
        throw StateError('The signed-out request route must stay local.');
      }),
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        persistSession: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  testWidgets('V2 request fits each viewport and guards guest submission', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final doctor = UserModel(
      uid: 'fixture-doctor',
      role: UserRole.doctor,
      name: 'Dr. Sara Example',
      specialization: 'Cardiologist',
      title: 'MBBS, FCPS',
      consultationFee: 1500,
      isAvailable: true,
      isDoctorVerified: true,
    );

    for (final width in [320.0, 360.0, 393.0, 412.0, 480.0, 640.0]) {
      for (final locale in const ['en', 'fa', 'ur']) {
        tester.view.physicalSize = Size(width, 852);
        tester.view.padding = const FakeViewPadding(top: 52, bottom: 32);
        tester.view.viewPadding = tester.view.padding;
        SharedPreferences.setMockInitialValues({
          V2LocalePreference.preferenceKey: locale,
        });
        await tester.pumpWidget(
          V2LocaleHost(
            key: ValueKey((width, locale)),
            child: MaterialApp(
              home: PatientConsultationRequestScreen(doctor: doctor),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(V2ChatHeader), findsOneWidget);
        expect(find.byType(V2LockedVideoAction), findsOneWidget);
        expect(find.text('Rs. 1,500'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }

    SharedPreferences.setMockInitialValues({
      V2LocalePreference.preferenceKey: 'en',
    });
    await tester.pumpWidget(
      V2LocaleHost(
        key: const ValueKey('guest guard'),
        child: MaterialApp(
          home: PatientConsultationRequestScreen(doctor: doctor),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send request'));
    await tester.pumpAndSettle();
    expect(find.text('Log in to request a consultation'), findsOneWidget);
    expect(find.byType(V2ConsultationCountdown), findsNothing);
    await tester.tap(find.bySemanticsLabel('Not now'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Send request'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

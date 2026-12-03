import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/foundation.dart';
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
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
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
        final backArrow = tester.widget<V2Artwork>(
          find.byWidgetPredicate(
            (widget) => widget is V2Artwork && widget.name == 'chat_back',
          ),
        );
        expect(backArrow.width, 24);
        expect(backArrow.directional, isTrue);
        expect(find.byType(V2LockedVideoAction), findsOneWidget);
        expect(
          find.text(locale == 'fa' ? '۱٬۵۰۰ روپیهٔ پاکستان' : 'Rs. 1,500'),
          findsOneWidget,
        );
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
    final subtitle = tester.widget<Text>(
      find.text('The doctor has 30 minutes to accept.'),
    );
    expect(subtitle.style!.fontWeight, FontWeight.w400);
    expect(subtitle.style!.fontSize, 15);
    await tester.tap(find.bySemanticsLabel('Add money'));
    await tester.pumpAndSettle();
    expect(find.text('Log in to add money'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Log in'));
    await tester.pumpAndSettle();
    expect(find.byType(V2AuthSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(V2AuthSheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send request'));
    await tester.pumpAndSettle();
    final title = tester.widget<Text>(
      find.text('Log in to request a consultation'),
    );
    expect(title.style!.fontSize, 20);
    expect(title.style!.fontWeight, FontWeight.w500);
    for (final text in ['Not now', 'Log in']) {
      final label = tester.widget<Text>(
        find.descendant(
          of: find.byType(V2ConfirmationSheet),
          matching: find.text(text),
        ),
      );
      expect(label.style!.fontSize, 16);
      expect(label.style!.fontWeight, FontWeight.w500);
    }
    expect(find.byType(V2ConsultationCountdown), findsNothing);
    await tester.tap(find.bySemanticsLabel('Not now'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Send request'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    expect(tester.takeException(), isNull);
  });
}

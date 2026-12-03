import 'package:darmaan/core/services/consultation_fixture_development.dart';
import 'package:darmaan/presentation/auth/screens/login/splash_screen.dart';
import 'package:darmaan/core/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_in_app_messaging/firebase_in_app_messaging.dart';
import 'package:darmaan/core/helpers/push_notification_service.dart';
import 'package:darmaan/widgets/offline_status_banner.dart';
import 'package:darmaan/core/services/secure_supabase_local_storage.dart';
import 'package:darmaan/core/services/public_directory_development.dart';
import 'package:darmaan/core/services/server_clock_service.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'firebase_options.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (consultationFixtureDevelopment || publicDirectoryDevelopment) {
    GoogleFonts.config.allowRuntimeFetching = false;
  }
  runApp(const MyApp(initialize: _initialize));
}

Future<void> _initialize() async {
  if (consultationFixtureDevelopment) {
    await initializeConsultationFixture();
    return;
  }

  if (publicDirectoryDevelopment) {
    await Supabase.initialize(
      url: PublicDirectoryDevelopmentClient.sdkOrigin,
      publishableKey: 'darman-public-directory-development',
      httpClient: PublicDirectoryDevelopmentClient(),
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        persistSession: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
    return;
  }

  // Restore authentication and Firebase concurrently to keep cold-start call
  // acceptance as short as possible.
  await Future.wait<Object?>([
    Supabase.initialize(
      url: darmanBackendUrl,
      publishableKey: darmanPublishableKey,
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: SecureSupabaseLocalStorage(
          persistSessionKey: 'sb-bnwvwlkiwgbtmvltzenp-auth-token',
        ),
      ),
    ),
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
  ]);

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.dumpErrorToConsole(details);
  };
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  const liveReview =
      !kReleaseMode && bool.fromEnvironment('DARMAN_LIVE_REVIEW');
  await Future.wait([
    FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(!liveReview),
    FirebaseInAppMessaging.instance.setAutomaticDataCollectionEnabled(
      !liveReview,
    ),
    FirebaseInAppMessaging.instance.setMessagesSuppressed(liveReview),
    PushNotificationService.instance.initialize(),
    ServerClockService.instance.initialize(),
  ]);
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initialize});

  final Future<void> Function()? initialize;

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ServerClockService.instance,
      builder: (_, __) => ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        ensureScreenSize: true,
        fontSizeResolver: FontSizeResolvers.radius,
        builder: (_, __) => V2LocaleHost(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'darman',
            theme: AppTheme.light(),
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              return OfflineStatusBanner(
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: .9,
                  maxScaleFactor: 1.2,
                  child: child,
                ),
              );
            },
            home: SplashScreen(
              initialize: initialize,
              loadDestination: consultationFixtureDevelopment
                  ? consultationFixtureDestination
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

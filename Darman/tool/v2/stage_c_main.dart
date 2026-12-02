import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/theme/app_theme.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/auth/screens/login/splash_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await Supabase.initialize(
    url: 'http://127.0.0.1:9',
    publishableKey: 'darman-stage-c-synthetic',
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: false,
      detectSessionInUri: false,
      persistSession: false,
      localStorage: EmptyLocalStorage(),
    ),
  );
  runApp(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      ensureScreenSize: true,
      builder: (_, _) => V2LocaleHost(
        child: MaterialApp(
          title: 'Darman V2 Development',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: SplashScreen(
            loadDestination: (_) async =>
                const PatientHomeScreen(loadGuestCatalogue: _loadCatalogue),
          ),
        ),
      ),
    ),
  );
}

Future<List<UserModel>> _loadCatalogue() async => [
  for (final (id, name, specialty, years, fee, codes, available) in const [
    (
      'synthetic-a',
      'Dr. Sara Example',
      'Cardiologist',
      8,
      1500.0,
      ['en', 'fa'],
      true,
    ),
    (
      'synthetic-b',
      'Dr. Bilal Example',
      'Dermatologist',
      5,
      1200.0,
      ['en', 'ur', 'bal'],
      true,
    ),
    (
      'synthetic-c',
      'Dr. Noor Example',
      'Pediatrician',
      9,
      1700.0,
      ['ur', 'fa'],
      false,
    ),
    (
      'synthetic-d',
      'Dr. Meher Example',
      'General Physician',
      6,
      1200.0,
      ['ur', 'bal'],
      false,
    ),
  ])
    UserModel(
      uid: id,
      name: name,
      role: UserRole.doctor,
      specialization: specialty,
      experienceYears: years,
      consultationFee: fee,
      spokenLanguageCodes: codes,
      isDoctorVerified: true,
      isProfileCompleted: true,
      isAvailable: available,
    ),
];

import 'package:darmaan/core/helpers/push_notification_service.dart';
import 'package:darmaan/core/utils/auth_navigator.dart';
import 'package:darmaan/core/services/offline_cache_service.dart';
import 'package:darmaan/core/services/public_directory_development.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/splash.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.initialize, this.loadDestination});

  final Future<void> Function()? initialize;
  final Future<Widget?> Function(BuildContext)? loadDestination;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Widget? _target;
  bool _startupFailed = false;
  late bool _joiningCall = widget.initialize == null && _hasAcceptedCall;

  bool get _hasAcceptedCall =>
      !publicDirectoryDevelopment &&
      widget.loadDestination == null &&
      PushNotificationService.instance.hasPendingAcceptedIncomingCall;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _decideNextScreen();
    });
  }

  Future<void> _decideNextScreen() async {
    if (widget.initialize case final initialize?) {
      if (_startupFailed) setState(() => _startupFailed = false);
      try {
        await initialize();
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            context: ErrorDescription('while initializing Darman'),
          ),
        );
        if (mounted) setState(() => _startupFailed = true);
        return;
      }
      if (!mounted) return;
      if (_hasAcceptedCall) setState(() => _joiningCall = true);
    }
    final destination = widget.loadDestination;
    if (destination != null) {
      final target = await destination(context);
      if (mounted && target != null) setState(() => _target = target);
      return;
    }
    if (publicDirectoryDevelopment) {
      setState(() => _target = const PatientHomeScreen());
      return;
    }

    final auth = Supabase.instance.client.auth;
    var session = auth.currentSession;
    final cachedUser = session == null
        ? await OfflineCacheService.instance.readUser()
        : null;

    // On a cold app start, persisted authentication can take a moment to be
    // restored. Do not classify the user as a guest during that window.
    if (session == null && cachedUser == null) {
      try {
        await auth.onAuthStateChange.first.timeout(const Duration(seconds: 3));
      } catch (_) {
        // A genuinely signed-out user may not produce another auth event.
      }
      session = auth.currentSession;
    }

    // A verified phone session may reopen with an expired access token while
    // its refresh token is still valid. Refresh it before routing.
    if (session?.isExpired == true) {
      try {
        final response = await auth.refreshSession();
        session = response.session;
      } catch (_) {
        // Keep the last locally-restored identity when the device is offline.
        // Repositories will serve encrypted cached data until Supabase can
        // refresh the session after connectivity returns.
      }
    }

    if (!mounted) return;

    final target = session == null && cachedUser == null
        ? const PatientHomeScreen()
        : await AuthNavigator.resolveTarget(context);
    if (mounted && target != null) setState(() => _target = target);
  }

  @override
  Widget build(BuildContext context) {
    if (_target case final target?) {
      return _joiningCall ? target : V2SplashReveal(child: target);
    }
    if (_joiningCall) {
      return const Scaffold(
        backgroundColor: Color(0xFF0B141A),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF24343C), Color(0xFF0B141A)],
            ),
          ),
          child: SizedBox.expand(
            child: SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.videocam_rounded, color: Colors.white, size: 42),
                    SizedBox(height: 22),
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 20),
                    Text(
                      'Joining video consultation…',
                      style: TextStyle(color: Colors.white, fontSize: 17),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    const frame = V2SplashFrame(
      progress: 0,
      child: ColoredBox(color: V2Colors.surface),
    );
    if (!_startupFailed) return frame;
    return Stack(
      fit: StackFit.expand,
      children: [
        frame,
        SafeArea(
          minimum: const EdgeInsets.all(24),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 174,
              child: V2PrimaryButton(
                label: V2Strings.forLocale(
                  V2LocaleHost.of(context)?.value,
                )['retry'],
                onPressed: _decideNextScreen,
                fill: V2Colors.surface,
                foreground: V2Colors.brand,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

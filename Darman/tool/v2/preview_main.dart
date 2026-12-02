import 'dart:math' as math;

import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/discovery.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Synthetic data only. The preview Android host packages this entrypoint
/// with its own Android identity and a manifest with no network permission.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final route = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
  final path = Uri.parse(route).pathSegments;
  final surface = StageBSurface.values.firstWhere(
    (value) => value.name == path.firstOrNull,
    orElse: () => StageBSurface.menu,
  );
  final prefs = V2LocalePreference(await SharedPreferences.getInstance());
  final language = path.elementAtOrNull(1);
  if (language != null)
    await prefs.select(V2LocalePreference.resolve(language));
  runApp(
    ValueListenableBuilder(
      valueListenable: prefs,
      builder: (_, locale, _) => StageBPreviewApp(
        key: ValueKey(locale),
        initialSurface: surface,
        locale: locale,
        onLocale: prefs.select,
      ),
    ),
  );
}

enum StageBSurface {
  menu,
  discovery,
  search,
  portrait,
  auth,
  chat,
  splash,
  splashStart,
  splashMid,
  splashEnd,
  countdown,
  medicines,
}

class StageBPreviewApp extends StatelessWidget {
  const StageBPreviewApp({
    super.key,
    this.initialSurface = StageBSurface.menu,
    this.locale = const Locale('en'),
    this.onLocale,
    this.monitorFixture,
  });

  final StageBSurface initialSurface;
  final Locale locale;
  final ValueChanged<Locale>? onLocale;
  final ImageProvider? monitorFixture;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Darman V2 Preview',
    debugShowCheckedModeBanner: false,
    locale: locale,
    supportedLocales: v2Locales,
    localizationsDelegates: const [
      V2Strings.delegate,
      V2WidgetsLocalizations.delegate,
      v2MaterialDelegate,
      v2CupertinoDelegate,
    ],
    theme: ThemeData(useMaterial3: true),
    home: V2Surface(
      child: _StageBPreview(
        initialSurface: initialSurface,
        onLocale: onLocale,
        monitorFixture: monitorFixture,
      ),
    ),
  );
}

class _Doctor {
  const _Doctor(this.name, this.specialty, this.category, this.languages);
  final String name;
  final String specialty;
  final String category;
  final Set<String> languages;
}

const _doctors = [
  _Doctor('Dr. Sara Example', 'Cardiologist', 'cardio', {'fa', 'ur', 'en'}),
  _Doctor('Dr. Bilal Example', 'Dermatologist', 'skin', {'bal', 'ur', 'en'}),
];

class _StageBPreview extends StatefulWidget {
  const _StageBPreview({
    required this.initialSurface,
    this.onLocale,
    this.monitorFixture,
  });
  final StageBSurface initialSurface;
  final ValueChanged<Locale>? onLocale;
  final ImageProvider? monitorFixture;

  @override
  State<_StageBPreview> createState() => _StageBPreviewState();
}

class _StageBPreviewState extends State<_StageBPreview> {
  late StageBSurface _surface;
  final _search = TextEditingController();
  final _phone = TextEditingController(text: '300 000 0000');
  final _message = TextEditingController();
  String? _specialty;
  String? _language;
  _Doctor _selectedDoctor = _doctors.first;
  StageBSurface _portraitOrigin = StageBSurface.discovery;

  V2Strings get strings => V2Strings.of(context);

  @override
  void initState() {
    super.initState();
    _surface = widget.initialSurface;
  }

  @override
  void dispose() {
    _search.dispose();
    _phone.dispose();
    _message.dispose();
    super.dispose();
  }

  void _show(StageBSurface surface) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _surface = surface);
  }

  void _back() {
    _show(switch (_surface) {
      StageBSurface.search => StageBSurface.discovery,
      StageBSurface.portrait => _portraitOrigin,
      StageBSurface.medicines => StageBSurface.discovery,
      _ => StageBSurface.menu,
    });
  }

  void _showPortrait(_Doctor doctor, StageBSurface origin) {
    _selectedDoctor = doctor;
    _portraitOrigin = origin;
    _show(StageBSurface.portrait);
  }

  void _showConversation(_Doctor doctor) {
    _selectedDoctor = doctor;
    _show(StageBSurface.chat);
  }

  void _leaveSearch() {
    _search.clear();
    _specialty = null;
    _language = null;
    _back();
  }

  @override
  Widget build(BuildContext context) {
    final warm =
        _surface == StageBSurface.splashStart ||
        _surface == StageBSurface.splashMid ||
        _surface == StageBSurface.splash;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: warm ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: _surface == StageBSurface.menu,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          body: switch (_surface) {
            StageBSurface.menu => _menu(),
            StageBSurface.discovery => _discovery(),
            StageBSurface.search => _expandedSearch(),
            StageBSurface.portrait => _portrait(),
            StageBSurface.auth => _authentication(),
            StageBSurface.chat => _conversation(),
            StageBSurface.splash => V2SplashReveal(
              child: _discovery(),
              onFinished: () => _show(StageBSurface.discovery),
            ),
            StageBSurface.splashStart => V2SplashFrame(
              progress: 0,
              child: _discovery(),
            ),
            StageBSurface.splashMid => V2SplashFrame(
              progress: .5,
              authoredMidpoint: true,
              child: _discovery(),
            ),
            StageBSurface.splashEnd => _discovery(),
            StageBSurface.countdown => V2ChatWallpaper(
              state: V2WallpaperState.waitingPartial,
              child: Center(
                child: V2ConsultationCountdown(
                  label: strings['waiting'],
                  remaining: const Duration(minutes: 14),
                  total: const Duration(minutes: 30),
                ),
              ),
            ),
            StageBSurface.medicines => _discovery(medicines: true),
          },
        ),
      ),
    );
  }

  Widget _menu() => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(V2Metrics.edge),
      children: [
        Text(
          'Darman V2 Preview',
          style: v2Type(25, 32, weight: FontWeight.w500),
        ),
        if (widget.onLocale != null)
          Wrap(
            spacing: 8,
            children: [
              for (final (code, label) in [
                ('en', 'English'),
                ('fa', 'فارسی'),
                ('ur', 'اردو'),
              ])
                TextButton(
                  onPressed: () => widget.onLocale!(Locale(code)),
                  child: Text(label),
                ),
            ],
          ),
        for (final surface in StageBSurface.values.skip(1))
          ListTile(title: Text(surface.name), onTap: () => _show(surface)),
      ],
    ),
  );

  Widget _discovery({bool medicines = false}) => SafeArea(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 15, 24, 0),
          child: V2DiscoveryHeader(
            searchLabel: strings['search'],
            profileLabel: strings['profile'],
            onSearch: () => _show(StageBSurface.search),
            onProfile: () => _show(StageBSurface.auth),
          ),
        ),
        Expanded(
          child: medicines
              ? ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(strings['delivery'], style: v2Type(16, 20)),
                    const SizedBox(height: 8),
                    Text(
                      strings['comingSoon'],
                      style: v2Type(20, 26, weight: FontWeight.w500),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 27, 24, 0),
                  children: [
                    for (final doctor in _doctors)
                      _tile(doctor, StageBSurface.discovery),
                  ],
                ),
        ),
        V2NavigationBar(
          destinations: [
            V2NavDestination(strings['doctors'], 'doctors'),
            V2NavDestination(strings['medicines'], 'medicines'),
            V2NavDestination(strings['wallet'], 'wallet'),
          ],
          selected: medicines ? 1 : 0,
          onSelected: (index) {
            if (index == 0) _show(StageBSurface.discovery);
            if (index == 1) _show(StageBSurface.medicines);
          },
        ),
      ],
    ),
  );

  Widget _tile(_Doctor doctor, StageBSurface origin) => V2DoctorTile(
    name: doctor.name,
    specialty: doctor.specialty,
    verifiedLabel: strings['verified'],
    photoLabel: strings['portrait'],
    verified: true,
    available: true,
    showDivider: origin != StageBSurface.search,
    onOpen: () => _showConversation(doctor),
    onPhoto: () => _showPortrait(doctor, origin),
  );

  Widget _expandedSearch() {
    final needle = _search.text.trim().toLowerCase();
    final narrowed =
        needle.isNotEmpty || _specialty != null || _language != null;
    final doctors = _doctors
        .where(
          (doctor) =>
              (_specialty == null || doctor.category == _specialty) &&
              (_language == null || doctor.languages.contains(_language)) &&
              '${doctor.name} ${doctor.specialty}'.toLowerCase().contains(
                needle,
              ),
        )
        .toList();
    final title = narrowed
        ? '${doctors.length} ${strings[doctors.length == 1 ? 'result' : 'results']}'
        : strings['doctors'];
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 0),
            child: V2SearchField(
              controller: _search,
              hint: strings['search'],
              backLabel: strings['back'],
              onBack: _leaveSearch,
              filtered: narrowed,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsetsDirectional.only(start: 24, top: 24),
              children: [
                V2FilterGroup(
                  title: strings['specialties'],
                  children: [
                    for (final (key, width) in [
                      ('general', 87.0),
                      ('cardio', 80.0),
                      ('skin', 65.0),
                      ('child', 70.0),
                      ('women', 85.0),
                      ('dental', 79.0),
                      ('mental', 81.0),
                      ('eye', 63.0),
                    ])
                      V2FilterChip(
                        key: ValueKey(key),
                        label: strings[key],
                        minimumWidth: width,
                        icon: key == 'cardio' && _specialty == key
                            ? 'specialty_cardio_selected'
                            : 'specialty_$key',
                        selected: _specialty == key,
                        onPressed: () => setState(
                          () => _specialty = _specialty == key ? null : key,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 17),
                V2FilterGroup(
                  title: strings['languages'],
                  children: [
                    for (final (code, label, width) in [
                      (null, strings['all'], 49.0),
                      ('fa', 'فارسی', 65.0),
                      ('ur', 'اردو', 58.0),
                      ('bal', 'بلوچی', 67.0),
                      ('en', 'English', 73.0),
                    ])
                      V2FilterChip(
                        key: ValueKey(code ?? 'all'),
                        label: label,
                        minimumWidth: width,
                        arabicScript: code != null && code != 'en',
                        selected: code != null && _language == code,
                        onPressed: () => setState(
                          () => _language = _language == code ? null : code,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 17),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: v2Type(
                          14,
                          18,
                          weight: FontWeight.w500,
                          color: V2Colors.searchInk,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final doctor in doctors)
                        _tile(doctor, StageBSurface.search),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _portrait() => Stack(
    fit: StackFit.expand,
    children: [
      if (_portraitOrigin == StageBSurface.search)
        _expandedSearch()
      else
        _discovery(),
      ModalBarrier(
        color: V2Colors.portraitShade.withValues(
          alpha: V2Colors.portraitPaintOpacity * V2Colors.portraitLayerOpacity,
        ),
        dismissible: true,
        semanticsLabel: strings['dismiss'],
        onDismiss: _back,
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          final viewport = MediaQuery.paddingOf(context);
          final top = math.max(
            viewport.top,
            math.min(
              (constraints.maxHeight - 322) * 200 / 530,
              constraints.maxHeight - viewport.bottom,
            ),
          );
          return Padding(
            padding: EdgeInsets.only(top: top, bottom: viewport.bottom),
            child: Align(
              alignment: Alignment.topCenter,
              child: V2PortraitPreview(
                fee: 'Rs. 1,500',
                experience: '8 years',
                consultLabel: strings['consult'],
                onConsult: () => _showConversation(_selectedDoctor),
              ),
            ),
          );
        },
      ),
    ],
  );

  Widget _authentication() => Stack(
    fit: StackFit.expand,
    children: [
      SafeArea(
        child: Column(
          children: [
            V2AccountBar(
              title: strings['profile'],
              backLabel: strings['back'],
              onBack: _back,
            ),
            Expanded(
              child: Align(
                alignment: const Alignment(0, -.32),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 48),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: V2Colors.paleBlue,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const V2Artwork('guest_profile', width: 30),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        strings['guestTitle'],
                        textAlign: TextAlign.center,
                        style: v2Type(
                          25,
                          32,
                          weight: FontWeight.w500,
                          tracking: -4,
                          percent: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        strings['guestDescription'],
                        textAlign: TextAlign.center,
                        style: v2Type(
                          15,
                          21,
                          color: V2Colors.ink.withValues(alpha: .69),
                        ),
                      ),
                      const SizedBox(height: 52),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ModalBarrier(
        color: V2AuthSheet.scrim,
        dismissible: true,
        semanticsLabel: strings['dismiss'],
        onDismiss: _back,
      ),
      LayoutBuilder(
        builder: (context, size) => Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: size.maxHeight - MediaQuery.paddingOf(context).top,
            ),
            child: V2SheetSurface(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.paddingOf(context).bottom,
                ),
                child: V2AuthSheet(
                  title: strings['signIn'],
                  phoneLabel: strings['phone'],
                  countryLabel: strings['country'],
                  countryCode: '+92',
                  number: _phone,
                  sendLabel: strings['sendCode'],
                  registerLabel: strings['register'],
                  closeLabel: strings['dismiss'],
                  onClose: _back,
                  onCountry: () {},
                  onSend: () {},
                  onRegister: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _conversation() => SafeArea(
    bottom: false,
    child: Column(
      children: [
        const SizedBox(height: 10),
        V2ChatHeader(
          name: _selectedDoctor.name,
          specialty: '${_selectedDoctor.specialty} | MBBS, FCPS',
          backLabel: strings['back'],
          videoLabel: strings['video'],
          verifiedLabel: strings['verified'],
          onBack: _back,
          onVideo: () {},
        ),
        const SizedBox(height: 15),
        Expanded(
          child: V2ChatWallpaper(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      24,
                      18,
                      24,
                      12,
                    ),
                    children: [
                      V2DateMarker(strings['today']),
                      const SizedBox(height: 13),
                      ..._messages(),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    11,
                    0,
                    11,
                    18 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: V2MessageComposer(
                    hint: strings['message'],
                    attachLabel: strings['attach'],
                    voiceLabel: strings['voice'],
                    onAttach: () {},
                    onVoice: () {},
                    controller: _message,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  List<Widget> _messages() => [
    const V2MessageBubble(
      mine: true,
      content: V2MessageText(
        'Hi, I’d like to discuss a follow-up.',
        '3:41 PM',
        mine: true,
      ),
    ),
    const SizedBox(height: 10),
    const V2MessageBubble(
      mine: false,
      content: V2MessageText(
        'Of course. What would you like to discuss?',
        '3:42 PM',
        mine: false,
      ),
    ),
    for (final (mine, duration, time) in [
      (true, '0:12', '3:43 PM'),
      (false, '0:08', '3:44 PM'),
    ]) ...[
      const SizedBox(height: 10),
      V2MessageBubble(
        mine: mine,
        width: 246,
        avatarBackground: mine
            ? V2Colors.neutral
            : V2Colors.surface.withValues(alpha: .7215686440467834),
        padding: const EdgeInsetsDirectional.fromSTEB(11, 10, 21, 8),
        content: V2VoiceMessage(
          mine: mine,
          duration: duration,
          time: time,
          playLabel: strings['play'],
          onPlay: () {},
          waveform: V2Artwork(
            mine ? 'wave_outgoing' : 'wave_incoming',
            width: 170,
            height: 26,
          ),
        ),
      ),
    ],
    const SizedBox(height: 10),
    V2MessageBubble(
      mine: true,
      width: 232,
      padding: const EdgeInsets.all(4),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Image(
              image:
                  widget.monitorFixture ??
                  const AssetImage('assets/v2/fixtures/monitor.png'),
              width: 224,
              height: 118,
              fit: BoxFit.cover,
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4, right: 7),
            child: V2MessageTime('3:45 PM', mine: true, line: 15),
          ),
        ],
      ),
    ),
    const SizedBox(height: 10),
    V2MessageBubble(
      mine: false,
      padding: const EdgeInsetsDirectional.fromSTEB(11, 11, 11, 2),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: V2Colors.paleBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const V2Artwork('file', width: 23),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 48, top: 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Follow-up notes.pdf',
                      style: v2Type(
                        14,
                        18,
                        weight: FontWeight.w500,
                        tracking: -3,
                        percent: true,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'PDF · 240 KB',
                      style: v2Type(
                        11,
                        15,
                        tracking: -1,
                        percent: true,
                        color: V2Colors.detail,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Transform.translate(
              offset: const Offset(0, -2),
              child: Text(
                '3:46 PM',
                textDirection: TextDirection.ltr,
                style: v2Type(
                  11,
                  15,
                  tracking: -1,
                  percent: true,
                  color: V2Colors.detail,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  ];
}

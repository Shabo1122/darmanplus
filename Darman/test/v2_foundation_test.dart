import 'dart:io';
import 'dart:ui' as ui;

import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/discovery.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/splash.dart';
import 'package:darmaan/presentation/home/chat/chat_attachment_tray.dart';
import 'package:darmaan/presentation/home/chat/chat_voice_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/v2/preview_main.dart';

final _monitor = MemoryImage(
  File('tool/v2/fixtures/monitor.png').readAsBytesSync(),
);
const _capturePath = String.fromEnvironment('STAGE_B_QA_DIR');
const _screens = [
  StageBSurface.discovery,
  StageBSurface.search,
  StageBSurface.portrait,
  StageBSurface.auth,
  StageBSurface.chat,
  StageBSurface.splashStart,
  StageBSurface.splashMid,
  StageBSurface.splashEnd,
];

void _viewport(
  WidgetTester tester,
  Size size, {
  double dpr = 1,
  double textScale = 1,
  double keyboard = 0,
}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = size * dpr;
  tester.view.padding = FakeViewPadding(
    top: 53 * dpr,
    bottom: keyboard == 0 ? 32 * dpr : 0,
  );
  tester.view.viewPadding = FakeViewPadding(top: 53 * dpr, bottom: 32 * dpr);
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (family, filename) in [
      ('V2 Outfit', 'Outfit'),
      ('V2 Vazirmatn', 'Vazirmatn'),
    ]) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/v2/fonts/$filename.ttf'));
      await loader.load();
    }
  });

  testWidgets('reference viewport paints all approved preview surfaces', (
    tester,
  ) async {
    _viewport(tester, const Size(393, 852));
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final surface in _screens) {
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: StageBPreviewApp(
            key: ValueKey(surface),
            initialSurface: surface,
            monitorFixture: _monitor,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: surface.name);
      if (surface == StageBSurface.discovery) {
        expect(
          tester.getTopLeft(find.byType(V2DiscoveryHeader)),
          const Offset(24, 68),
        );
        expect(find.byType(V2DoctorTile), findsNWidgets(2));
      }
      if (surface == StageBSurface.portrait) {
        expect(
          tester.getSize(find.byType(V2PortraitPreview)),
          const Size(258, 322),
        );
        expect(tester.getTopLeft(find.byType(V2PortraitPreview)).dy, 200);
      }
      if (surface == StageBSurface.auth) {
        expect(tester.getTopLeft(find.byType(V2AuthSheet)).dy, closeTo(464, 1));
      }
      if (surface == StageBSurface.chat) {
        expect(tester.getTopLeft(find.byType(V2ChatWallpaper)).dy, 130);
        expect(find.byType(V2MessageBubble), findsNWidgets(6));
      }
      if (_capturePath.isNotEmpty) {
        if (surface == StageBSurface.chat) {
          await tester.runAsync(
            () => precacheImage(
              _monitor,
              tester.element(find.byType(V2ChatWallpaper)),
            ),
          );
        }
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          try {
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await Directory(_capturePath).create(recursive: true);
            await File(
              '$_capturePath/${surface.name}.png',
            ).writeAsBytes(png.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }
    }
  });

  testWidgets('six widths with density, scaling, RTL and keyboard insets', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (width, height, dpr) in [
      (320.0, 640.0, 1.0),
      (360.0, 802.0, 2.0),
      (393.0, 852.0, 2.75),
      (412.0, 915.0, 3.0),
      (480.0, 914.0, 2.0),
      (640.0, 520.0, 1.5),
    ]) {
      for (final locale in v2Locales) {
        for (final surface in [
          StageBSurface.discovery,
          StageBSurface.search,
          StageBSurface.portrait,
          StageBSurface.auth,
          StageBSurface.chat,
        ]) {
          final key = ValueKey((width, locale, surface));
          _viewport(
            tester,
            Size(width, height),
            dpr: dpr,
            textScale: locale.languageCode == 'en' ? 1 : 1.5,
            keyboard:
                surface == StageBSurface.auth || surface == StageBSurface.search
                ? 230
                : 0,
          );
          await tester.pumpWidget(
            StageBPreviewApp(
              key: key,
              initialSurface: surface,
              monitorFixture: _monitor,
              locale: locale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$key');
          final scaffold = tester.element(find.byType(Scaffold));
          expect(
            Directionality.of(scaffold),
            locale.languageCode == 'en' ? TextDirection.ltr : TextDirection.rtl,
          );
          if (surface == StageBSurface.auth) {
            final field = tester.widget<TextField>(find.byType(TextField));
            expect(field.textDirection, TextDirection.ltr);
            await tester.ensureVisible(find.byType(V2PrimaryButton));
            expect(tester.takeException(), isNull, reason: '$key sheet scroll');
          }
        }
      }
    }
  });

  testWidgets(
    'doctor chat actions expand inline and collapse from the header',
    (tester) async {
      _viewport(tester, const Size(320, 680), textScale: 1.5);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var expanded = false;
      var ended = 0;
      var endedFollowUp = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: V2Localized(
            child: Scaffold(
              body: SafeArea(
                child: StatefulBuilder(
                  builder: (context, setState) => Column(
                    children: [
                      V2ChatHeader(
                        name: 'Sample patient with a long display name',
                        specialty: 'Patient',
                        backLabel: 'Back',
                        videoLabel: 'Video call',
                        verifiedLabel: 'Verified',
                        verified: false,
                        onBack: () {},
                        onVideo: () {},
                        actionsMenu: V2IconAction(
                          label: 'Consultation actions',
                          onPressed: () => setState(() => expanded = !expanded),
                          art: const Icon(Icons.more_horiz),
                        ),
                      ),
                      V2ChatReveal(
                        child: expanded
                            ? V2ChatFinishPanel(
                                onEndConsultation: () => ended++,
                                onEndFollowUp: () => endedFollowUp++,
                              )
                            : null,
                      ),
                      const Expanded(
                        child: SizedBox.expand(key: ValueKey('messages')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = find.byType(V2ChatHeader);
      final messages = find.byKey(const ValueKey('messages'));
      final messageHeight = tester.getSize(messages).height;
      expect(tester.getSize(header).height, lessThanOrEqualTo(56));
      expect(find.bySemanticsLabel('Video call'), findsOneWidget);
      expect(find.text('End consultation'), findsNothing);
      final toggle = find.bySemanticsLabel('Consultation actions');
      await tester.tap(toggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      final expandingHeight = tester.getSize(messages).height;
      await tester.pumpAndSettle();
      expect(expandingHeight, lessThan(messageHeight));
      expect(tester.getSize(messages).height, lessThan(expandingHeight));
      expect(
        tester.getTopLeft(find.byType(V2ChatFinishPanel)).dy,
        tester.getBottomLeft(header).dy,
      );
      expect(ended, 0);
      await tester.tap(find.text('End consultation'));
      await tester.tap(find.text('End follow-up'));
      expect(ended, 1);
      expect(endedFollowUp, 1);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('End consultation'), findsNothing);
      expect(tester.getSize(messages).height, messageHeight);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('multiline chat keeps the composer and controls on screen', (
    tester,
  ) async {
    _viewport(tester, const Size(320, 620), keyboard: 290, textScale: 1.3);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox.shrink()),
              V2MessageComposer(
                controller: controller,
                hint: 'Message',
                attachLabel: 'Attach',
                voiceLabel: 'Send',
                onAttach: () {},
                onVoice: () {},
                maxLines: 5,
              ),
            ],
          ),
        ),
      ),
    );
    final field = find.byType(TextField);
    final composer = find.byType(V2MessageComposer);
    final closedHeight = tester.getSize(composer).height;
    expect(
      tester.widget<TextField>(field).textInputAction,
      TextInputAction.newline,
    );
    const draft =
        'First line\nSecond line\nThird line\nFourth line\nFifth line\nSixth line';
    await tester.enterText(field, draft);
    await tester.pumpAndSettle();
    final expandedHeight = tester.getSize(composer).height;
    expect(controller.text, draft);
    expect(expandedHeight, greaterThan(closedHeight));
    expect(tester.getBottomLeft(composer).dy, lessThanOrEqualTo(330));
    expect(find.bySemanticsLabel('Attach'), findsOneWidget);
    expect(find.bySemanticsLabel('Send'), findsOneWidget);
    await tester.enterText(field, '$draft\nSeventh line');
    await tester.pumpAndSettle();
    expect(tester.getSize(composer).height, expandedHeight);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attachment tray previews photos and expands on swipe', (
    tester,
  ) async {
    _viewport(tester, const Size(360, 800));
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    const photos = MethodChannel('com.fluttercandies/photo_manager');
    var permission = 2;
    var requests = 0;
    String? chosen;
    var expanded = false;
    final thumbnail = File('tool/v2/fixtures/monitor.png').readAsBytesSync();
    messenger.setMockMethodCallHandler(photos, (call) async {
      switch (call.method) {
        case 'getPermissionState':
          return permission;
        case 'requestPermissionExtend':
          requests++;
          return permission = 3;
        case 'getAssetsByRange':
          return {
            'data': [
              for (var i = 1; i <= 12; i++)
                {
                  'id': 'fixture-photo-$i',
                  'type': 1,
                  'width': 196,
                  'height': 196,
                },
            ],
          };
        case 'getThumb':
          return thumbnail;
      }
      fail('Unexpected photo operation ${call.method}');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(photos, null));
    await tester.pumpWidget(
      MaterialApp(
        home: V2Localized(
          child: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) => SizedBox(
                  width: 340,
                  height: expanded ? 465 : 306,
                  child: ChatAttachmentTray(
                    expanded: expanded,
                    onExpand: () => setState(() => expanded = true),
                    onCollapse: () => setState(() => expanded = false),
                    onCamera: () {},
                    onGallery: () {},
                    onDocument: () {},
                    onPhoto: (asset) => chosen = asset.id,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 0);
    expect(find.text('Gallery'), findsOneWidget);
    await tester.tap(find.text('Allow access to recent photos'));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.bySemanticsLabel('Recent photo 8'), findsOneWidget);
    expect(find.bySemanticsLabel('Recent photo 9'), findsNothing);
    await tester.drag(
      find.bySemanticsLabel('Recent photo 6'),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    expect(expanded, isTrue);
    final ninth = find.bySemanticsLabel('Recent photo 9');
    expect(ninth, findsOneWidget);
    expect(chosen, isNull);
    await tester.tap(ninth);
    expect(chosen, 'fixture-photo-9');
    await tester.drag(
      find.bySemanticsLabel('Recent photo 1'),
      const Offset(0, 100),
    );
    await tester.pumpAndSettle();
    expect(expanded, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'swipe to reply keeps a small badge and settles with the bubble',
    (tester) async {
      _viewport(tester, const Size(393, 852));
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      var replies = 0;
      final message = find.byKey(const ValueKey('reply-test-message'));
      final badge = find.byKey(const ValueKey('swipe-reply-badge'));
      final arrow = find.byWidgetPredicate(
        (widget) => widget is V2Artwork && widget.name == 'chat_reply',
      );

      Future<void> show(
        TextDirection direction, {
        required bool mine,
        bool enabled = true,
      }) {
        return tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: V2SwipeToReply(
                      mine: mine,
                      onReply: enabled ? () => replies++ : null,
                      child: V2MessageBubble(
                        mine: mine,
                        content: const SizedBox(
                          key: ValueKey('reply-test-message'),
                          height: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      Future<TestGesture> drag(double direction, double distance) async {
        final gesture = await tester.startGesture(tester.getCenter(message));
        await gesture.moveBy(Offset(24 * direction, 0));
        await tester.pump();
        await gesture.moveBy(Offset(distance * direction, 0));
        await tester.pump();
        return gesture;
      }

      for (final (textDirection, mine, direction) in [
        (TextDirection.ltr, true, -1.0),
        (TextDirection.ltr, false, 1.0),
        (TextDirection.rtl, true, 1.0),
        (TextDirection.rtl, false, -1.0),
      ]) {
        await show(textDirection, mine: mine);
        final rest = tester.getCenter(message).dx;
        final previous = replies;
        expect(badge, findsNothing);

        final wrongWay = await drag(-direction, 70);
        expect(badge, findsNothing);
        await wrongWay.moveBy(Offset(direction * 94, 0));
        await tester.pump();
        expect(badge, findsNothing);
        await wrongWay.up();
        expect(replies, previous);

        final partial = await drag(direction, 14);
        expect(badge, findsOneWidget);
        await partial.up();
        await tester.pumpAndSettle();
        expect(replies, previous);
        expect(badge, findsNothing);

        final cancelled = await drag(direction, 90);
        await cancelled.cancel();
        await tester.pumpAndSettle();
        expect(replies, previous);
        expect(badge, findsNothing);

        final ready = await drag(direction, 90);
        expect(tester.getSize(badge), const Size.square(28));
        expect(tester.getSize(arrow), const Size.square(17));
        expect(
          tester.getCenter(message).dx,
          closeTo(rest + direction * 44, .01),
        );
        expect(replies, previous);
        await ready.up();
        expect(replies, previous + 1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 55));
        final settlingDistance = (tester.getCenter(message).dx - rest).abs();
        expect(settlingDistance, greaterThan(0));
        expect(settlingDistance, lessThan(44));
        await tester.pumpAndSettle();
        expect(tester.getCenter(message).dx, rest);
        expect(badge, findsNothing);
      }

      await show(TextDirection.ltr, mine: true, enabled: false);
      final disabled = await drag(-1, 90);
      await disabled.up();
      expect(replies, 4);
      expect(badge, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reply swipe opens and reopens the keyboard with a V2 preview', (
    tester,
  ) async {
    _viewport(tester, const Size(320, 620), textScale: 1.3, keyboard: 200);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final focus = FocusNode();
    final draft = TextEditingController(text: 'Unsent draft');
    addTearDown(focus.dispose);
    addTearDown(draft.dispose);
    var replying = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                V2SwipeToReply(
                  mine: true,
                  onReply: () {
                    setState(() => replying = true);
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => V2MessageComposer.requestKeyboard(focus),
                    );
                  },
                  child: const V2MessageBubble(
                    mine: true,
                    content: Text('Original message'),
                  ),
                ),
                const Spacer(),
                V2ChatReveal(
                  child: replying
                      ? V2ReplyPreview(
                          title: 'Replying to your message',
                          snippet: 'Original message',
                          dismissLabel: 'Cancel reply',
                          onDismiss: () => setState(() => replying = false),
                        )
                      : null,
                ),
                V2MessageComposer(
                  hint: 'Message',
                  attachLabel: 'Attach',
                  voiceLabel: 'Send',
                  controller: draft,
                  focusNode: focus,
                  onAttach: null,
                  onVoice: null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final message = find.text('Original message').first;
    final preview = find.byType(V2ReplyPreview);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.drag(message, const Offset(-90, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    final reveal = find.ancestor(
      of: preview,
      matching: find.byType(SizeTransition),
    );
    final partial = tester.getSize(reveal).height;
    expect(partial, greaterThan(0));
    await tester.pumpAndSettle();
    expect(tester.getSize(reveal).height, greaterThan(partial));
    expect(
      tester.getBottomLeft(preview).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(V2MessageComposer)).dy),
    );
    expect(focus.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(draft.text, 'Unsent draft');

    tester.testTextInput.hide();
    await tester.drag(message, const Offset(-90, 0));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.bySemanticsLabel('Cancel reply'));
    await tester.pumpAndSettle();
    expect(preview, findsNothing);
    expect(focus.hasFocus, isTrue);
    expect(draft.text, 'Unsent draft');
    expect(tester.takeException(), isNull);
  });

  testWidgets('mic grows while held and still sends, discards or locks', (
    tester,
  ) async {
    var starts = 0;
    var locked = 0;
    var handsFreeStarts = 0;
    final releases = <bool>[];
    var holding = false;
    var cancelProgress = 0.0;
    await tester.pumpWidget(
      MaterialApp(
        home: V2Localized(
          child: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) => ChatVoiceHoldButton(
                  holding: holding,
                  onStart: () => setState(() {
                    starts++;
                    holding = true;
                  }),
                  onRelease: (send) => setState(() {
                    releases.add(send);
                    holding = false;
                  }),
                  onLock: () => setState(() {
                    locked++;
                    holding = false;
                  }),
                  onTapRecord: () => handsFreeStarts++,
                  onCancelProgress: (progress) => cancelProgress = progress,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final button = find.bySemanticsLabel('Voice message');
    final circle = find.byKey(const ValueKey('voice-mic-circle'));
    final restingWidth = tester.getRect(circle).width;
    expect(restingWidth, 48);
    await tester.tap(button);
    expect(handsFreeStarts, 1);
    expect(starts, 0);

    Future<TestGesture> hold() async {
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 250));
      return gesture;
    }

    final earlyRelease = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 120));
    await earlyRelease.up();
    expect(starts, 0);
    expect(handsFreeStarts, 2);
    expect(releases, isEmpty);

    final sending = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final pressedWidth = tester.getRect(circle).width;
    expect(pressedWidth, greaterThan(restingWidth));
    expect(holding, isFalse);
    await tester.pump(const Duration(milliseconds: 150));
    expect(holding, isTrue);
    await tester.pumpAndSettle();
    expect(tester.getRect(circle).width, greaterThanOrEqualTo(68));
    expect(tester.getSize(button).width, restingWidth);
    final lockGuide = find.byKey(const ValueKey('voice-lock-guide'));
    expect(tester.getSize(lockGuide).height, greaterThan(70));
    await sending.up();
    expect(holding, isFalse);
    await tester.pumpAndSettle();
    expect(tester.getRect(circle).width, restingWidth);
    final cancelling = await hold();
    await cancelling.moveBy(const Offset(-36, 0));
    expect(cancelProgress, closeTo(.5, .01));
    await cancelling.moveBy(const Offset(36, 0));
    expect(cancelProgress, 0);
    expect(releases, [true]);
    await cancelling.moveBy(const Offset(-100, 0));
    await cancelling.up();
    final locking = await hold();
    await tester.pumpAndSettle();
    final initialHeight = tester.getCenter(circle).dy;
    await locking.moveBy(const Offset(0, -46));
    await tester.pump();
    expect(tester.getCenter(circle).dy, lessThan(initialHeight - 20));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is V2Artwork && widget.name == 'consult_lock',
      ),
      findsOneWidget,
    );
    expect(locked, 0);
    await locking.moveBy(const Offset(0, -44));
    await locking.up();
    final interrupted = await hold();
    await interrupted.cancel();
    await tester.pumpAndSettle();
    expect(starts, 4);
    expect(handsFreeStarts, 2);
    expect(releases, [true, false, false]);
    expect(locked, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tap reaches hands-free controls with explicit send and discard',
    (tester) async {
      _viewport(tester, const Size(320, 480), dpr: 2, textScale: 1.5);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var handsFree = false;
      var paused = false;
      var sent = 0;
      var discarded = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: V2Localized(
            child: Scaffold(
              bottomNavigationBar: StatefulBuilder(
                builder: (context, setState) => handsFree
                    ? ChatLockedVoiceControls(
                        elapsed: const Duration(seconds: 4),
                        paused: paused,
                        recording: true,
                        waveform: const [.2, .5, .3],
                        onDelete: () => setState(() {
                          discarded++;
                          handsFree = false;
                        }),
                        onPause: () => setState(() => paused = !paused),
                        onSend: () => setState(() {
                          sent++;
                          handsFree = false;
                        }),
                      )
                    : Align(
                        alignment: AlignmentDirectional.centerEnd,
                        heightFactor: 1,
                        child: ChatVoiceHoldButton(
                          holding: false,
                          onStart: () =>
                              fail('A tap must select hands-free mode'),
                          onRelease: (_) => fail('A tap must never auto-send'),
                          onLock: () =>
                              fail('A tap must not trigger slide lock'),
                          onTapRecord: () => setState(() {
                            handsFree = true;
                            paused = false;
                          }),
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
      final mic = find.bySemanticsLabel('Voice message');
      await tester.tap(mic);
      await tester.pumpAndSettle();
      expect(find.text('00:04'), findsOneWidget);
      expect(sent, 0);
      await tester.tap(find.bySemanticsLabel('Pause recording'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Resume recording'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Discard recording'));
      await tester.pumpAndSettle();
      expect(discarded, 1);
      expect(sent, 0);

      await tester.tap(mic);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pumpAndSettle();
      expect(sent, 1);
      expect(mic, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'voice playback uses the V2 controls and retains message metadata',
    (tester) async {
      _viewport(tester, const Size(320, 480), dpr: 2, textScale: 1.5);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var playing = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 214,
                child: StatefulBuilder(
                  builder: (context, setState) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final mine in [false, true])
                        V2VoiceMessage(
                          mine: mine,
                          duration: '0:10',
                          metadata: Text(
                            mine ? '3:14 PM · Delivered' : '3:13 PM',
                          ),
                          playLabel: playing
                              ? 'Pause voice message'
                              : 'Play voice message',
                          playing: playing,
                          playExtent: 44,
                          onPlay: () => setState(() => playing = !playing),
                          waveform: V2VoiceWaveform(
                            mine: mine,
                            progress: playing ? .4 : 0,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Finder art(String name) => find.byWidgetPredicate(
        (widget) => widget is V2Artwork && widget.name == name,
      );
      expect(art('play_incoming'), findsOneWidget);
      expect(art('play_outgoing'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Play voice message').first);
      await tester.pumpAndSettle();
      expect(art('chat_pause'), findsNWidgets(2));
      expect(art('wave_outgoing'), findsNWidgets(2));
      expect(find.text('3:14 PM · Delivered'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Pause voice message').first);
      await tester.pumpAndSettle();
      expect(art('play_incoming'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('confirmation sheet scrolls and dispatches its own actions', (
    tester,
  ) async {
    _viewport(
      tester,
      const Size(320, 480),
      dpr: 2,
      textScale: 1.5,
      keyboard: 180,
    );
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var canceled = 0;
    var confirmed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: V2Surface(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: V2ConfirmationSheet(
                title: 'تأیید عملیات',
                description: 'آیا مطمئن هستید که می‌خواهید ادامه دهید؟',
                cancelLabel: 'انصراف',
                confirmLabel: 'تأیید عملیات',
                onCancel: () => canceled++,
                onConfirm: () => confirmed++,
                icon: const V2Artwork('auth_close', width: 20),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final buttons = find.byType(V2PrimaryButton);
    await tester.ensureVisible(buttons.first);
    await tester.tap(buttons.first);
    await tester.tap(buttons.last);
    expect(canceled, 1);
    expect(confirmed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search combines and independently clears synthetic filters', (
    tester,
  ) async {
    _viewport(tester, const Size(393, 852));
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const StageBPreviewApp(initialSurface: StageBSurface.search),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cardio');
    await tester.pumpAndSettle();
    expect(find.byType(V2DoctorTile), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fa')));
    await tester.pumpAndSettle();
    expect(find.byType(V2DoctorTile), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('skin')));
    await tester.pumpAndSettle();
    expect(find.byType(V2DoctorTile), findsNothing);
    await tester.tap(find.byKey(const ValueKey('skin')));
    await tester.pumpAndSettle();
    expect(find.byType(V2DoctorTile), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('all')));
    await tester.pumpAndSettle();
    expect(find.byType(V2DoctorTile), findsOneWidget);
  });

  testWidgets('V2 styling stays inside the participating subtree', (
    tester,
  ) async {
    const legacy = Color(0xff663399);
    const legacyKey = ValueKey('legacy-wallet-theme');
    const v2Key = ValueKey('v2-theme');
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: const ColorScheme.light(primary: legacy)),
        home: const Column(
          children: [
            Text('Legacy wallet', key: legacyKey),
            V2Surface(child: Text('V2', key: v2Key)),
          ],
        ),
      ),
    );
    expect(
      Theme.of(tester.element(find.byKey(legacyKey))).colorScheme.primary,
      legacy,
    );
    expect(
      Theme.of(tester.element(find.byKey(v2Key))).colorScheme.primary,
      V2Colors.brand,
    );
    expect(
      V2Colors.portraitPaintOpacity * V2Colors.portraitLayerOpacity,
      closeTo(.32, .000001),
    );
  });

  testWidgets('splash observes timing and reveals caller content', (
    tester,
  ) async {
    _viewport(tester, const Size(393, 852));
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const StageBPreviewApp(initialSurface: StageBSurface.splash),
    );
    final frame = find.byType(V2SplashFrame);
    await tester.pump();
    Future<void> play(int milliseconds) async {
      for (var remaining = milliseconds; remaining > 0;) {
        final step = remaining < 16 ? remaining : 16;
        await tester.pump(Duration(milliseconds: step));
        remaining -= step;
      }
    }

    await play(209);
    expect(tester.widget<V2SplashFrame>(frame).progress, 0);
    await play(1);
    expect(tester.widget<V2SplashFrame>(frame).progress, 0);
    await play(445);
    expect(
      tester.widget<V2SplashFrame>(frame).progress,
      V2SplashReveal.easing.transform(.5),
    );
    await play(445);
    expect(tester.widget<V2SplashFrame>(frame).progress, 1);
    expect(find.byType(V2DiscoveryHeader), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);
    expect(V2SplashReveal.delay.inMilliseconds, 210);
    expect(V2SplashReveal.reveal.inMilliseconds, 890);
  });

  testWidgets('splash keeps its reveal after a stalled startup frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      const StageBPreviewApp(initialSurface: StageBSurface.splash),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    final frame = find.byType(V2SplashFrame);
    expect(tester.widget<V2SplashFrame>(frame).progress, 0);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.widget<V2SplashFrame>(frame).progress, greaterThan(0));
    expect(tester.widget<V2SplashFrame>(frame).progress, lessThan(1));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(frame, findsNothing);
    expect(find.byType(V2DiscoveryHeader), findsOneWidget);
  });

  test(
    'application locale preference defaults, persists and limits supported codes',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await SharedPreferences.getInstance();
      final pref = V2LocalePreference(storage);
      expect(pref.value, const Locale('en'));
      expect(await pref.select(const Locale('fa')), isTrue);
      expect(V2LocalePreference(storage).value, const Locale('fa'));
      expect(await pref.select(const Locale('ur')), isTrue);
      expect(V2LocalePreference(storage).value, const Locale('ur'));
      expect(await pref.select(const Locale('bal')), isTrue);
      expect(pref.value, const Locale('en'));
      pref.dispose();
    },
  );
}

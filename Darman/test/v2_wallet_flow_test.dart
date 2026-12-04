import 'dart:async';
import 'dart:convert';

import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_consultation_request_screen.dart';
import 'package:darmaan/presentation/home/wallet/screens/doctor_withdrawal_screen.dart';
import 'package:darmaan/presentation/home/wallet/screens/manual_transfer_payment_screen.dart';
import 'package:darmaan/presentation/home/wallet/screens/wallet_transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> waitForWallet(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 20));
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
  }
  expect(finder, findsOneWidget);
}

void expectGrayWalletBalance(
  WidgetTester tester,
  Finder balance,
  String actionLabel,
) {
  final balancePanel = find.ancestor(
    of: balance,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color == V2Colors.field,
    ),
  );
  expect(balancePanel, findsOneWidget);
  final action = find.widgetWithText(V2PrimaryButton, actionLabel);
  expect(tester.widget<V2PrimaryButton>(action).fill, V2Colors.brand);
  expect(find.descendant(of: balancePanel, matching: action), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const userId = 'fixture-patient';
  final calls = <String>[];
  String? receiptPath;
  var doctorWallet = false;
  Future<int?>? nextWalletBalance;
  var walletReads = 0;
  final withdrawals = <Map<String, dynamic>>[];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'wallet-widget-fixture',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        persistSession: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        expect(request.url.origin, 'http://127.0.0.1:9');
        final path = request.url.path;
        final stamp = DateTime.utc(2026, 12, 3, 8).toIso8601String();
        Object payload;
        if (path == '/rest/v1/users') {
          walletReads++;
          final pendingBalance = nextWalletBalance;
          final balance = pendingBalance == null ? 700 : await pendingBalance;
          if (balance == null) {
            return http.Response(
              jsonEncode({'message': 'Wallet temporarily unavailable'}),
              400,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          payload = {
            'uid': userId,
            'role': 'patient',
            'name': 'Fixture Patient',
            'wallet_balance': balance,
            'wallet_reserved_balance': 250,
            'wallet_recovery_due': 100,
          };
        } else if (path == '/rest/v1/rpc/get_my_wallet_transactions') {
          payload = doctorWallet
              ? [
                  {
                    'id': 'earning-test',
                    'amount': 300,
                    'transaction_type': 'doctor_earning',
                    'counterpart_name': 'Fixture Patient',
                    'booking_id': 'fixture-booking-reference',
                    'created_at': stamp,
                    'balance_after': 700,
                    'metadata': {'gross_fee': 400, 'commission': 100},
                  },
                  {
                    'id': 'withdrawal-test',
                    'amount': -150,
                    'transaction_type': 'doctor_withdrawal',
                    'created_at': stamp,
                  },
                ]
              : [
                  {
                    'id': 'credit-test',
                    'top_up_request_id': 'legacy-request',
                    'amount': 900,
                    'transaction_type': 'wallet_top_up',
                    'created_at': stamp,
                    'balance_after': 900,
                  },
                  {
                    'id': 'debit-test',
                    'amount': -200,
                    'transaction_type': 'consultation_payment',
                    'created_at': stamp,
                    'counterpart_name': 'Dr. Fixture',
                    'balance_after': 700,
                  },
                ];
        } else if (path == '/functions/v1/create-doctor-withdrawal-request') {
          expect(request.method, 'POST');
          withdrawals.add(
            Map<String, dynamic>.from(jsonDecode(request.body) as Map),
          );
          payload = {'ok': true};
        } else if (path.startsWith('/storage/v1/object/wallet-receipts/')) {
          expect(request.method, 'POST');
          calls.add('upload');
          receiptPath = path.split('/wallet-receipts/').last;
          expect(receiptPath, startsWith('$userId/'));
          payload = {'Key': 'wallet-receipts/$receiptPath'};
        } else if (path == '/functions/v1/create-manual-wallet-top-up') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          switch (body['action']) {
            case 'list_accounts':
              payload = {
                'accounts': [
                  for (final (code, country, key, value) in [
                    ('ubl', 'PK', 'iban', 'PK0000000000000000000000'),
                    ('sadapay', 'PK', 'account_number', '03000000000'),
                    ('easypaisa', 'PK', 'account_number', '03000000001'),
                    ('mehr_iran', 'IR', 'sheba', 'IR000000000000000000000000'),
                  ])
                    {
                      'code': code,
                      'country': country,
                      'holder': 'Fixture recipient',
                      'fields': [
                        {'key': key, 'value': value},
                      ],
                    },
                ],
              };
            case 'list_requests':
              payload = {
                'requests': [
                  {
                    'id': 'pending-request',
                    'status': 'pending',
                    'payment_account_code': 'sadapay',
                    'created_at': '2026-12-03T10:00:00Z',
                  },
                  {
                    'id': 'rejected-request',
                    'status': 'failed',
                    'payment_account_code': 'easypaisa',
                    'created_at': '2026-12-03T09:00:00Z',
                  },
                  {
                    'id': 'legacy-request',
                    'status': 'succeeded',
                    'payment_account_code': null,
                    'created_at': stamp,
                    'amount': 900,
                  },
                ],
              };
            default:
              calls.add('submit');
              expect(body, {
                'receipt_url': receiptPath,
                'payment_account_code': 'sadapay',
              });
              payload = {
                'top_up': {'id': 'fixture-top-up', 'status': 'pending'},
              };
          }
        } else {
          throw StateError('Unexpected wallet fixture request: $path');
        }
        return http.Response(
          jsonEncode(payload),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    final now = DateTime.now().toUtc();
    final claims = base64Url
        .encode(
          utf8.encode(
            jsonEncode({
              'sub': userId,
              'exp':
                  now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
                  1000,
            }),
          ),
        )
        .replaceAll('=', '');
    await Supabase.instance.client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'eyJhbGciOiJub25lIn0.$claims.Zml4dHVyZQ',
        'refresh_token': 'test',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': userId,
          'aud': 'authenticated',
          'created_at': now.toIso8601String(),
        },
      }),
    );
  });

  tearDownAll(() => Supabase.instance.dispose());

  testWidgets('Wallet keeps loaded activity during tab refresh and failure', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    addTearDown(() => nextWalletBalance = null);

    Widget wallet(int refreshToken) => V2LocaleHost(
      child: MaterialApp(
        home: WalletTransactionsScreen(
          embedded: true,
          refreshToken: refreshToken,
        ),
      ),
    );

    final initialBalance = Completer<int?>();
    nextWalletBalance = initialBalance.future;
    final readsBeforeMount = walletReads;
    await tester.pumpWidget(wallet(0));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(wallet(1));
    initialBalance.complete(700);
    await waitForWallet(tester, find.text('Rs. 700.00'));
    expect(walletReads - readsBeforeMount, 1);

    final refreshedBalance = Completer<int?>();
    nextWalletBalance = refreshedBalance.future;
    await tester.pumpWidget(wallet(2));
    await tester.pumpWidget(wallet(3));
    expect(find.text('Rs. 700.00'), findsOneWidget);
    expect(find.text('Pending review'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    refreshedBalance.complete(800);
    await waitForWallet(tester, find.text('Rs. 800.00'));
    expect(walletReads - readsBeforeMount, 2);

    final failedBalance = Completer<int?>();
    nextWalletBalance = failedBalance.future;
    await tester.pumpWidget(wallet(4));
    failedBalance.complete(null);
    final retry = find.widgetWithText(TextButton, 'Try again');
    await waitForWallet(tester, retry);
    expect(find.text('Rs. 800.00'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    nextWalletBalance = Future.value(875);
    await tester.tap(retry);
    await waitForWallet(tester, find.text('Rs. 875.00'));
    expect(retry, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'patient Wallet shows transfer status, preserves transactions and opens Add money',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const V2LocaleHost(
          child: MaterialApp(home: WalletTransactionsScreen(embedded: true)),
        ),
      );
      await waitForWallet(tester, find.text('Rs. 700.00'));
      await tester.pumpAndSettle();
      expect(
        find.text('Rs. 700.00'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((widget) => widget.data)
            .join(' | '),
      );
      expectGrayWalletBalance(tester, find.text('Rs. 700.00'), 'Add money');
      expect(find.text('Reserved for consultations'), findsOneWidget);
      expect(find.text('Amount due from a reversed payment'), findsOneWidget);
      final pending = find.text('Pending review');
      await waitForWallet(tester, pending);
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('Recent top-up requests'), findsNothing);
      expect(find.text('Approved'), findsNothing);
      await tester.ensureVisible(pending);
      await tester.tap(pending);
      await tester.pumpAndSettle();
      final receipt = find.byType(V2SheetSurface);
      expect(
        find.descendant(of: receipt, matching: find.text('Payment method')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('SadaPay')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('Request ID')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('Wallet credit')),
        findsNothing,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('Balance after')),
        findsNothing,
      );
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Wallet top-up'), 100);
      expect(find.text('Wallet top-up'), findsOneWidget);
      await tester.tap(find.text('Wallet top-up'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: receipt, matching: find.text('JazzCash')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('Approved')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: receipt, matching: find.text('Balance after')),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.bySemanticsLabel('Money out'), -100);
      await tester.tap(find.bySemanticsLabel('Money out'));
      await tester.pumpAndSettle();
      expect(find.text('Top-up request'), findsNothing);
      await tester.ensureVisible(find.text('Consultation payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Consultation payment'));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Fixture'), findsOneWidget);
      expect(find.text('Balance after'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.bySemanticsLabel('Add money'), -100);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Add money'));
      await waitForWallet(tester, find.text('UBL'));
      expect(find.byType(ManualTransferPaymentScreen), findsOneWidget);
      expect(find.byType(EditableText), findsNothing);
      expect(find.text('Bank Mehr Iran'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Iran'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bank Mehr Iran'));
      await tester.pumpAndSettle();
      expect(find.text('IR000000000000000000000000'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.text('IR000000000000000000000000'))
            .textDirection,
        TextDirection.ltr,
      );
      expect(find.text('UBL'), findsNothing);
    },
  );

  testWidgets(
    'manual transfer copies identifiers and uploads before amount-free submission',
    (tester) async {
      calls.clear();
      const image = 'assets/images/branding/jazzcash_icon.png';
      ImageSource? selected;
      bool? result;
      await tester.pumpWidget(
        V2LocaleHost(
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => ManualTransferPaymentScreen(
                        pickReceipt: (source) async {
                          selected = source;
                          return XFile(image);
                        },
                      ),
                    ),
                  );
                },
                child: const Text('Open payment'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open payment'));
      await waitForWallet(tester, find.text('SadaPay'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('UBL'));
      await tester.pumpAndSettle();
      expect(find.text('PK0000000000000000000000'), findsOneWidget);
      await tester.tap(find.text('Easypaisa'));
      await tester.pumpAndSettle();
      expect(find.text('03000000001'), findsOneWidget);
      await tester.tap(find.text('SadaPay'));
      await tester.pumpAndSettle();
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData')
          copied = call.arguments['text'] as String;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tap(find.byTooltip('Copy payment details'));
      expect(copied, '03000000000');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
      final submit = find.widgetWithText(V2PrimaryButton, 'Submit receipt');
      expect(tester.widget<V2PrimaryButton>(submit).onPressed, isNull);
      expect(tester.widget<V2PrimaryButton>(submit).fill, V2Colors.brand);
      await tester.scrollUntilVisible(find.text('Upload receipt'), 120);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Upload receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upload receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();
      expect(selected, ImageSource.gallery);
      await tester.runAsync(() async {
        await tester.tap(submit);
        for (var i = 0; i < 60 && !calls.contains('submit'); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await waitForWallet(tester, find.text('Receipt submitted'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(calls, ['upload', 'submit']);
      expect(find.text('Receipt submitted'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    },
  );
  testWidgets('consultation low balance opens the top-up and returns', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final doctor = UserModel(
      uid: 'fixture-doctor',
      role: UserRole.doctor,
      name: 'Dr. Sara Example',
      consultationFee: 1500,
      isAvailable: true,
      isDoctorVerified: true,
    );
    await tester.pumpWidget(
      V2LocaleHost(
        child: MaterialApp(
          home: PatientConsultationRequestScreen(
            doctor: doctor,
            startNewConsultation: true,
          ),
        ),
      ),
    );
    final send = find.bySemanticsLabel('Send request');
    await waitForWallet(tester, send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    expect(dialog, findsOneWidget);
    await tester.tap(
      find.descendant(of: dialog, matching: find.bySemanticsLabel('Add money')),
    );
    await waitForWallet(tester, find.text('UBL'));
    await tester.pumpAndSettle();
    expect(find.byType(ManualTransferPaymentScreen), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(send, findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(ManualTransferPaymentScreen), findsNothing);
  });

  testWidgets('transfer country stays on Pakistan in Persian and Urdu RTL', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 680);
    addTearDown(tester.view.reset);
    addTearDown(() => SharedPreferences.setMockInitialValues({}));

    for (final locale in const [Locale('fa'), Locale('ur')]) {
      SharedPreferences.setMockInitialValues({
        V2LocalePreference.preferenceKey: locale.languageCode,
      });
      final strings = V2Strings.forLocale(locale);
      await tester.pumpWidget(
        V2LocaleHost(
          key: ValueKey(locale),
          child: const MaterialApp(home: ManualTransferPaymentScreen()),
        ),
      );
      await waitForWallet(tester, find.text(strings['walletProviderUbl']));
      await tester.pumpAndSettle();
      expect(find.text(strings['walletProviderMehr']), findsNothing);
      await tester.tap(find.bySemanticsLabel(strings['walletIran']));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings['walletProviderMehr']));
      await tester.pumpAndSettle();
      final sheba = find.text('IR000000000000000000000000');
      expect(Directionality.of(tester.element(sheba)), TextDirection.rtl);
      final identifier = tester.widget<Text>(sheba);
      expect(identifier.textDirection, TextDirection.ltr);
      expect(identifier.maxLines, 1);
      expect(find.byType(EditableText), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'doctor wallet uses V2 activity, receipt and withdrawal controls',
    (tester) async {
      doctorWallet = true;
      withdrawals.clear();
      addTearDown(() => doctorWallet = false);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: WalletTransactionsScreen(isDoctor: true, embedded: true),
        ),
      );
      await waitForWallet(tester, find.text('Available balance'));
      expect(find.text('Reserved balance'), findsOneWidget);
      final balance = find.text('Rs. 700.00');
      expect(balance, findsOneWidget);
      expect(find.text('Add money'), findsNothing);
      expectGrayWalletBalance(tester, balance, 'Withdraw funds');

      final earning = find.text('Consultation earning');
      await tester.ensureVisible(earning);
      await tester.tap(earning);
      await tester.pumpAndSettle();
      expect(find.byType(V2SheetSurface), findsOneWidget);
      expect(find.text('Fixture Patient'), findsOneWidget);
      expect(find.text('25% • Rs. 100.00'), findsOneWidget);
      expect(find.text('You earned'), findsOneWidget);
      final closeReceipt = find.bySemanticsLabel('Done');
      await tester.ensureVisible(closeReceipt);
      await tester.tap(closeReceipt);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Money out'));
      await tester.pumpAndSettle();
      expect(find.text('Funds withdrawn'), findsOneWidget);
      expect(earning, findsNothing);

      final withdraw = find.bySemanticsLabel('Withdraw funds');
      await tester.ensureVisible(withdraw);
      await tester.tap(withdraw);
      await tester.pumpAndSettle();
      expect(find.byType(V2AccountBar), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '125.50');

      final chooseBank = find.text('Choose bank or wallet');
      await tester.ensureVisible(chooseBank);
      await tester.tap(chooseBank);
      await tester.pumpAndSettle();
      final sheet = find.byType(V2SheetSurface);
      final search = find.descendant(
        of: sheet,
        matching: find.byType(TextField),
      );
      await tester.enterText(search, 'Jazz');
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('JazzCash'));
      await tester.pumpAndSettle();

      await tester.enterText(fields.at(1), '012345');
      await tester.enterText(fields.at(2), 'Fixture Doctor');
      final submit = find.bySemanticsLabel('Request withdrawal');
      await tester.tap(submit);
      await waitForWallet(tester, find.text('Request submitted'));
      expect(withdrawals, [
        {
          'amount': 125.5,
          'bank_name': 'JazzCash',
          'account_number': '012345',
          'account_name': 'Fixture Doctor',
        },
      ]);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.bySemanticsLabel('Done'));
      await waitForWallet(tester, find.text('Available balance'));
      expect(find.text('Funds withdrawn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Persian withdrawals keep PKR and separate destination countries',
    (tester) async {
      withdrawals.clear();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        V2LocalePreference.preferenceKey: 'fa',
      });
      addTearDown(() => SharedPreferences.setMockInitialValues({}));
      final strings = V2Strings.forLocale(const Locale('fa'));
      await tester.pumpWidget(
        const V2LocaleHost(
          child: MaterialApp(
            home: DoctorWithdrawalScreen(availableBalance: 700),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      expect(
        Directionality.of(tester.element(fields.first)),
        TextDirection.rtl,
      );
      expect(find.textContaining('۷۰۰٫۰۰ روپیهٔ پاکستان'), findsOneWidget);
      await tester.enterText(fields.first, '۱۲۵٫۵۰');
      expect(parseAmountInput('۱۲۵٫۵۰'), 125.5);

      final chooseBank = find.text(strings['walletChooseBank']);
      await tester.ensureVisible(chooseBank);
      await tester.tap(chooseBank);
      await tester.pumpAndSettle();
      final search = find.descendant(
        of: find.byType(V2SheetSurface),
        matching: find.byType(TextField),
      );
      await tester.enterText(search, 'ملی');
      await tester.pumpAndSettle();
      final melli = find.bySemanticsLabel('بانک ملی ایران');
      expect(melli, findsOneWidget);
      expect(find.bySemanticsLabel('JazzCash'), findsNothing);

      await tester.tap(find.bySemanticsLabel(strings['walletPakistan']));
      await tester.pumpAndSettle();
      await tester.enterText(search, 'Jazz');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('JazzCash'), findsOneWidget);
      expect(melli, findsNothing);

      await tester.tap(find.bySemanticsLabel(strings['walletIran']));
      await tester.pumpAndSettle();
      await tester.enterText(search, 'ملی');
      await tester.pumpAndSettle();
      await tester.tap(melli);
      await tester.pumpAndSettle();
      expect(find.text(strings['walletIranAccountNumber']), findsOneWidget);

      await tester.enterText(fields.at(1), '۱۲۳۴۵۶۷');
      await tester.enterText(fields.at(2), 'پزشک نمونه');
      await tester.tap(
        find.bySemanticsLabel(strings['walletRequestWithdrawal']),
      );
      await waitForWallet(
        tester,
        find.text(strings['walletWithdrawalSubmitted']),
      );
      expect(withdrawals, [
        {
          'amount': 125.5,
          'bank_name': 'Iran: Bank Melli Iran',
          'account_number': '1234567',
          'account_name': 'پزشک نمونه',
        },
      ]);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.bySemanticsLabel(strings['done']));
      await tester.pumpAndSettle();
    },
  );
}

import 'dart:convert';

import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/presentation/home/wallet/screens/doctor_withdrawal_screen.dart';
import 'package:darmaan/presentation/home/wallet/screens/jazzcash_payment_screen.dart';
import 'package:darmaan/presentation/home/wallet/screens/wallet_transactions_screen.dart';
import 'package:flutter/material.dart';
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
  final paymentQr = find.byWidgetPredicate(
    (widget) =>
        widget is Image &&
        widget.image == const NetworkImage('http://127.0.0.1:9/test-qr.png'),
  );
  final calls = <String>[];
  String? receiptPath;
  var doctorWallet = false;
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
          payload = {
            'wallet_balance': 700,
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
        } else if (path == '/functions/v1/get-manual-payment-qr') {
          expect(request.method, 'POST');
          calls.add('qr');
          payload = {'qr_url': 'http://127.0.0.1:9/test-qr.png'};
        } else if (path.startsWith('/storage/v1/object/wallet-receipts/')) {
          expect(request.method, 'POST');
          calls.add('upload');
          receiptPath = path.split('/wallet-receipts/').last;
          expect(receiptPath, startsWith('$userId/'));
          payload = {'Key': 'wallet-receipts/$receiptPath'};
        } else if (path == '/functions/v1/create-manual-wallet-top-up') {
          calls.add('submit');
          expect(jsonDecode(request.body), {'receipt_url': receiptPath});
          payload = {
            'top_up': {
              'id': 'fixture-top-up',
              'status': 'pending',
              'receipt_url': receiptPath,
              'created_at': stamp,
            },
          };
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

  testWidgets('patient Wallet loads balance, filters, details and JazzCash', (
    tester,
  ) async {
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
    expect(find.text('Wallet top-up'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Money out'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Consultation payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consultation payment'));
    await tester.pumpAndSettle();
    expect(find.text('Dr. Fixture'), findsOneWidget);
    expect(find.text('Balance after'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.bySemanticsLabel('Add money'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Add money'));
    await waitForWallet(tester, paymentQr);
    await tester.pumpAndSettle();
    expect(find.byType(JazzCashPaymentScreen), findsOneWidget);
    expect(find.text('Pay with JazzCash'), findsOneWidget);
    expect(find.text('FindUs'), findsOneWidget);
    expect(paymentQr, findsOneWidget);
    final save = find.widgetWithText(V2PrimaryButton, 'Save QR code');
    expect(tester.widget<V2PrimaryButton>(save).foreground, V2Colors.ink);
    expect(tester.widget<V2PrimaryButton>(save).onPressed, isNotNull);
    expect(calls, ['qr']);
  });

  testWidgets('JazzCash receipt still uploads before submission', (
    tester,
  ) async {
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
                    builder: (_) => JazzCashPaymentScreen(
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
    await waitForWallet(tester, paymentQr);
    await tester.pumpAndSettle();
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
    await tester.pumpAndSettle();
    expect(calls, ['qr', 'upload', 'submit']);
    expect(find.text('Receipt submitted'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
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

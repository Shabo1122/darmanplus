import 'package:darmaan/design_v2/calendar.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _openCalendar(
  WidgetTester tester, {
  required V2CalendarPurpose purpose,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  required ValueChanged<DateTime?> onResult,
  String language = 'en',
}) async {
  SharedPreferences.setMockInitialValues({
    V2LocalePreference.preferenceKey: language,
  });
  await tester.pumpWidget(
    V2LocaleHost(
      child: MaterialApp(
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () async => onResult(
                  await showV2DatePicker(
                    context: context,
                    initialDate: initialDate,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    purpose: purpose,
                  ),
                ),
                child: const Text('Open calendar'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open calendar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('follow-up V2 calendar keeps its selectable dates and cancels', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    final results = <DateTime?>[];
    await _openCalendar(
      tester,
      purpose: V2CalendarPurpose.followUp,
      initialDate: DateTime(2026, 12, 4),
      firstDate: DateTime(2026, 12, 3),
      lastDate: DateTime(2026, 12, 12),
      onResult: results.add,
    );

    final dialog = find.byType(DatePickerDialog);
    final theme = DatePickerTheme.of(tester.element(dialog));
    expect(theme.backgroundColor, V2Colors.surface);
    expect(theme.headerBackgroundColor, V2Colors.paleBlue);
    expect(
      theme.dayBackgroundColor!.resolve({WidgetState.selected}),
      V2Colors.brand,
    );

    await tester.tap(find.text('2'));
    await tester.tap(find.text('16'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(results, [DateTime(2026, 12, 4)]);

    await tester.tap(find.text('Open calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('8'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(results.last, DateTime(2026, 12, 8));

    await tester.tap(find.text('Open calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(results.last, isNull);
    expect(results, hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('birth-date calendar keeps year browsing and manual date input', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 580);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final results = <DateTime?>[];
    await _openCalendar(
      tester,
      purpose: V2CalendarPurpose.birthDate,
      initialDate: DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime(2026, 12, 3),
      onResult: results.add,
    );
    expect(find.text('Date of birth'), findsOneWidget);

    final dialog = tester.element(find.byType(DatePickerDialog));
    final dates = MaterialLocalizations.of(dialog);
    await tester.tap(find.text(dates.formatMonthYear(DateTime(2000))));
    await tester.pumpAndSettle();
    expect(find.byType(YearPicker), findsOneWidget);

    await tester.tap(find.byTooltip(dates.inputDateModeButtonLabel));
    await tester.pumpAndSettle();
    final entry = find.byType(InputDatePickerFormField);
    final field = find.descendant(of: entry, matching: find.byType(TextField));
    await tester.enterText(field, '01/01/1899');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    expect(find.text(dates.dateOutOfRangeLabel), findsOneWidget);

    await tester.enterText(field, '07/20/1990');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(results, [DateTime(1990, 7, 20)]);
    expect(tester.takeException(), isNull);
  });

  for (final (language, width, height) in [
    ('fa', 320.0, 580.0),
    ('ur', 360.0, 720.0),
    ('fa', 412.0, 720.0),
    ('ur', 480.0, 720.0),
    ('fa', 640.0, 440.0),
  ]) {
    testWidgets('the $language calendar uses V2 locale and RTL at $width dp', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, height);
      addTearDown(tester.view.reset);
      final results = <DateTime?>[];
      await _openCalendar(
        tester,
        purpose: V2CalendarPurpose.month,
        initialDate: DateTime(2026, 3, 8),
        firstDate: DateTime(2020),
        lastDate: DateTime(2026, 12, 3),
        onResult: results.add,
        language: language,
      );
      final context = tester.element(find.byType(DatePickerDialog));
      expect(Directionality.of(context), TextDirection.rtl);
      expect(Localizations.localeOf(context).languageCode, language);
      final strings = V2Strings.forLocale(Locale(language));
      expect(find.text(strings['calendarChooseMonthDay']), findsOneWidget);
      await tester.tap(find.text(strings['done']));
      await tester.pumpAndSettle();
      expect(results, [DateTime(2026, 3, 8)]);
      expect(tester.takeException(), isNull);
    });
  }
}

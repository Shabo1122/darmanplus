import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'auth.dart';
import 'foundation.dart';
import 'localization.dart';

enum V2CalendarPurpose { date, birthDate, followUp, week, month }

/// Applies the V2 calendar to a single dialog. The caller owns date bounds and
/// handles the selection using its existing flow.
Future<DateTime?> showV2DatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  V2CalendarPurpose purpose = V2CalendarPurpose.date,
}) {
  final locale =
      V2LocaleHost.of(context)?.value ??
      V2LocalePreference.resolve(
        Localizations.maybeLocaleOf(context)?.languageCode,
      );
  final strings = V2Strings.forLocale(locale);
  final title =
      strings[switch (purpose) {
        V2CalendarPurpose.date => 'calendarChooseDate',
        V2CalendarPurpose.birthDate => 'dateOfBirth',
        V2CalendarPurpose.followUp => 'chooseFollowUpDate',
        V2CalendarPurpose.week => 'calendarChooseWeekDay',
        V2CalendarPurpose.month => 'calendarChooseMonthDay',
      }];

  return showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    barrierColor: V2AuthSheet.scrim,
    helpText: title,
    cancelText: strings['cancel'],
    confirmText: strings['done'],
    switchToInputEntryModeIcon: const _CalendarModeIcon('profile_edit'),
    switchToCalendarEntryModeIcon: const _CalendarModeIcon('pending_schedule'),
    builder: (context, child) => Localizations.override(
      context: context,
      locale: locale,
      delegates: GlobalMaterialLocalizations.delegates,
      child: V2Surface(child: _CalendarTheme(child: child!)),
    ),
  );
}

class _CalendarTheme extends StatelessWidget {
  const _CalendarTheme({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final arabicScript = Directionality.of(context) == TextDirection.rtl;
    final actionText = v2Type(
      14,
      19,
      weight: FontWeight.w500,
      arabicScript: arabicScript,
    );
    final number = v2Type(
      14,
      19,
      weight: FontWeight.w500,
      arabicScript: arabicScript,
    );
    final labelColor = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.disabled)) return V2Colors.muted;
      return states.contains(WidgetState.selected)
          ? V2Colors.surface
          : V2Colors.strongInk;
    });
    final selectedFill = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.selected) ? V2Colors.brand : null,
    );
    final feedback = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.focused) ||
          states.contains(WidgetState.hovered)) {
        return states.contains(WidgetState.selected)
            ? V2Colors.surface.withValues(alpha: .16)
            : V2Colors.paleBlue;
      }
      return null;
    });
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
      borderSide: BorderSide.none,
    );

    ButtonStyle action({required Color fill, required Color foreground}) =>
        TextButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: foreground,
          textStyle: actionText,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 19),
          shape: const StadiumBorder(),
        );

    return DatePickerTheme(
      data: DatePickerThemeData(
        backgroundColor: V2Colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(V2Metrics.sheetRadius),
        ),
        headerBackgroundColor: V2Colors.paleBlue,
        headerForegroundColor: V2Colors.strongInk,
        headerHelpStyle: v2Type(
          13,
          18,
          arabicScript: arabicScript,
          color: V2Colors.detail,
        ),
        headerHeadlineStyle: v2Type(
          25,
          31,
          weight: FontWeight.w500,
          arabicScript: arabicScript,
        ),
        dividerColor: V2Colors.separator,
        subHeaderForegroundColor: V2Colors.detail,
        toggleButtonTextStyle: v2Type(
          15,
          21,
          weight: FontWeight.w500,
          arabicScript: arabicScript,
        ),
        weekdayStyle: v2Type(
          12,
          17,
          arabicScript: arabicScript,
          color: V2Colors.detail,
        ),
        dayStyle: number,
        dayForegroundColor: labelColor,
        dayBackgroundColor: selectedFill,
        dayOverlayColor: feedback,
        todayBorder: const BorderSide(color: V2Colors.brand),
        todayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return V2Colors.muted;
          return states.contains(WidgetState.selected)
              ? V2Colors.surface
              : V2Colors.brand;
        }),
        todayBackgroundColor: selectedFill,
        yearStyle: number,
        yearForegroundColor: labelColor,
        yearBackgroundColor: selectedFill,
        yearOverlayColor: feedback,
        yearShape: const WidgetStatePropertyAll(StadiumBorder()),
        inputDecorationTheme: InputDecorationThemeData(
          filled: true,
          fillColor: V2Colors.field,
          border: field,
          enabledBorder: field,
          focusedBorder: field.copyWith(
            borderSide: const BorderSide(color: V2Colors.brand),
          ),
          errorBorder: field.copyWith(
            borderSide: BorderSide(color: theme.colorScheme.error),
          ),
          focusedErrorBorder: field.copyWith(
            borderSide: BorderSide(color: theme.colorScheme.error),
          ),
          labelStyle: v2Type(
            13,
            18,
            arabicScript: arabicScript,
            color: V2Colors.detail,
          ),
        ),
        cancelButtonStyle: action(
          fill: V2Colors.field,
          foreground: V2Colors.ink,
        ),
        confirmButtonStyle: action(
          fill: V2Colors.brand,
          foreground: V2Colors.surface,
        ),
      ),
      child: child,
    );
  }
}

class _CalendarModeIcon extends Icon {
  const _CalendarModeIcon(this.art) : super(null);

  final String art;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return V2Artwork(art, width: theme.size ?? 24, tint: theme.color);
  }
}

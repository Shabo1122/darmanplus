import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'localization.dart';

bool usesPersian(BuildContext context) => v2LanguageCode(context) == 'fa';

String pkrCurrencyLabel(BuildContext context) =>
    usesPersian(context) ? 'روپیهٔ پاکستان' : 'Rs.';

String formatPkr(BuildContext context, num amount, {int? decimals}) {
  final persian = usesPersian(context);
  final pattern = switch (decimals) {
    0 => '#,##0',
    2 => '#,##0.00',
    _ => '#,##0.##',
  };
  final number = NumberFormat(pattern, persian ? 'fa' : 'en').format(amount);
  final unit = pkrCurrencyLabel(context);
  return persian ? '$number\u00a0$unit' : '$unit $number';
}

String localizeAmountInput(String amount, {required bool persian}) {
  if (!persian) return normalizeDigits(amount).replaceAll('٫', '.');
  return amount.replaceAllMapped(RegExp(r'[0-9.]'), (match) {
    final char = match[0]!;
    if (char == '.') return '٫';
    return String.fromCharCode(char.codeUnitAt(0) - 48 + 0x06f0);
  });
}

String normalizeDigits(String value) =>
    value.replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (match) {
      final digit = match[0]!.codeUnitAt(0);
      return String.fromCharCode(
        48 + digit - (digit >= 0x06f0 ? 0x06f0 : 0x0660),
      );
    });

String _normalizeAmount(String value) =>
    normalizeDigits(value.trim()).replaceAll('٫', '.');

final _amountPattern = RegExp(r'^[0-9]*(?:\.[0-9]{0,2})?$');

double? parseAmountInput(String value) {
  final normalized = _normalizeAmount(value);
  if (!_amountPattern.hasMatch(normalized)) return null;
  final amount = double.tryParse(normalized);
  return amount != null && amount.isFinite ? amount : null;
}

class LocalizedAmountInputFormatter extends TextInputFormatter {
  const LocalizedAmountInputFormatter({required this.persian});

  final bool persian;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    final normalized = _normalizeAmount(newValue.text);
    if (newValue.text.trim() != newValue.text ||
        !_amountPattern.hasMatch(normalized)) {
      return oldValue;
    }
    return newValue.copyWith(
      text: localizeAmountInput(normalized, persian: persian),
    );
  }
}

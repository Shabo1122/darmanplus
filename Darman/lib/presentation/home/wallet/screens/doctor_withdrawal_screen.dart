import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/wallet/repository/wallet_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;

final _withdrawalSelectionTheme = TextSelectionThemeData(
  cursorColor: V2Colors.ink,
  selectionColor: V2Colors.ink.withValues(alpha: .16),
  selectionHandleColor: V2Colors.ink,
);

class DoctorWithdrawalScreen extends StatefulWidget {
  const DoctorWithdrawalScreen({super.key, required this.availableBalance});
  final double availableBalance;

  @override
  State<DoctorWithdrawalScreen> createState() => _DoctorWithdrawalScreenState();
}

class _DoctorWithdrawalScreenState extends State<DoctorWithdrawalScreen> {
  static const _banks = <String>[
    'Allied Bank',
    'Askari Bank',
    'Bank Alfalah',
    'Bank Al Habib',
    'Bank Islami',
    'Bank Makramah',
    'Bank of Khyber',
    'Bank of Punjab',
    'Dubai Islamic Bank Pakistan',
    'Faysal Bank',
    'HabibMetro Bank',
    'HBL',
    'JS Bank',
    'MCB Bank',
    'MCB Islamic Bank',
    'Meezan Bank',
    'National Bank of Pakistan',
    'Soneri Bank',
    'Standard Chartered Pakistan',
    'Sindh Bank',
    'UBL',
    'Zarai Taraqiati Bank',
    'Easypaisa',
    'JazzCash',
    'NayaPay',
    'SadaPay',
    'UPaisa',
    'Zindigi',
  ];

  final _repository = WalletRepository();
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _account = TextEditingController();
  final _accountName = TextEditingController();
  final _money = NumberFormat('#,##0.00');
  String? _bank;
  bool _submitting = false;

  @override
  void dispose() {
    _amount.dispose();
    _account.dispose();
    _accountName.dispose();
    super.dispose();
  }

  double get _amountValue => double.tryParse(_amount.text.trim()) ?? 0;
  bool get _exceeds => _amountValue > widget.availableBalance;

  Future<void> _submit() async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (amount > widget.availableBalance) return;
    setState(() => _submitting = true);
    try {
      await _repository.createDoctorWithdrawalRequest(
        amount: amount,
        bankName: _bank!,
        accountNumber: _account.text.trim(),
        accountName: _accountName.text.trim(),
      );
      if (!mounted) return;
      await _showSuccessDialog();
    } catch (error) {
      _showError(AppErrorMessage.from(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showSuccessDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: V2AuthSheet.scrim,
      builder: (dialogContext) => V2Localized(
        child: V2Surface(
          child: Builder(
            builder: (context) {
              final strings = V2Strings.of(context);
              return AlertDialog(
                scrollable: true,
                backgroundColor: V2Colors.surface,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(V2Metrics.sheetRadius),
                ),
                icon: const V2Artwork(
                  'connected_check',
                  width: 46,
                  tint: V2Colors.ink,
                ),
                title: Text(
                  strings['walletWithdrawalSubmitted'],
                  textAlign: TextAlign.center,
                  style: v2Type(21, 27, weight: FontWeight.w500),
                ),
                content: Text(
                  strings['walletWithdrawalWaiting'],
                  textAlign: TextAlign.center,
                  style: v2Type(14, 20, color: V2Colors.detail),
                ),
                actions: [
                  V2PrimaryButton(
                    label: strings['done'],
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      Navigator.pop(this.context, true);
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  InputDecoration _decoration(
    BuildContext context,
    String hint, {
    String? prefixText,
    bool hasError = false,
  }) {
    final error = Theme.of(context).colorScheme.error;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
      borderSide: BorderSide(color: color),
    );

    return InputDecoration(
      hintText: hint,
      hintStyle: v2Type(14, 20, color: V2Colors.detail),
      prefixText: prefixText,
      prefixStyle: v2Type(15, 21),
      filled: true,
      fillColor: V2Colors.field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      border: border(Colors.transparent),
      enabledBorder: border(hasError ? error : Colors.transparent),
      focusedBorder: border(hasError ? error : V2Colors.detail),
      errorBorder: border(error),
      focusedErrorBorder: border(error),
    );
  }

  Future<void> _pickBank(FormFieldState<String> state) async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: TextSelectionTheme(
            data: _withdrawalSelectionTheme,
            child: _BankSheet(banks: _banks, selected: _bank),
          ),
        ),
      ),
    );
    if (picked != null && mounted && state.mounted) {
      setState(() => _bank = picked);
      state.didChange(picked);
    }
  }

  Widget _bankField(V2Strings strings) => FormField<String>(
    initialValue: _bank,
    validator: (_) => _bank == null ? strings['walletBankRequired'] : null,
    builder: (state) {
      final error = Theme.of(state.context).colorScheme.error;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          V2Tap(
            radius: V2Metrics.fieldRadius,
            onTap: () => _pickBank(state),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
              decoration: BoxDecoration(
                color: V2Colors.field,
                borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
                border: state.hasError ? Border.all(color: error) : null,
              ),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      _bank ?? strings['walletChooseBank'],
                      overflow: TextOverflow.ellipsis,
                      style: v2Type(
                        14,
                        20,
                        color: _bank == null ? V2Colors.detail : V2Colors.ink,
                      ),
                    ),
                  ),
                  const V2Artwork(
                    'country_expand',
                    width: 16,
                    tint: V2Colors.detail,
                  ),
                ],
              ),
            ),
          ),
          if (state.hasError)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 15),
              child: Text(
                state.errorText!,
                style: v2Type(12, 16, color: error),
              ),
            ),
        ],
      );
    },
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: v2Type(14, 19, weight: FontWeight.w500)),
  );

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(
      child: TextSelectionTheme(
        data: _withdrawalSelectionTheme,
        child: Builder(builder: _buildForm),
      ),
    ),
  );

  Widget _buildForm(BuildContext context) {
    final strings = V2Strings.of(context);
    final error = Theme.of(context).colorScheme.error;
    final inputStyle = v2Type(15, 21);

    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            V2AccountBar(
              title: strings['walletWithdraw'],
              backLabel: strings['back'],
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  children: [
                    _label(strings['walletWithdrawalAmount']),
                    TextFormField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textDirection: TextDirection.ltr,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}'),
                        ),
                      ],
                      style: inputStyle,
                      onChanged: (_) => setState(() {}),
                      decoration: _decoration(
                        context,
                        strings['walletEnterAmount'],
                        prefixText: 'Rs. ',
                        hasError: _exceeds,
                      ),
                      validator: (value) {
                        final amount = double.tryParse(value?.trim() ?? '');
                        if (amount == null || amount <= 0) {
                          return strings['walletInvalidAmount'];
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _exceeds
                          ? strings['walletAmountExceeds']
                          : '${strings['walletAvailable']} · Rs. ${_money.format(widget.availableBalance)}',
                      style: v2Type(
                        13,
                        18,
                        weight: _exceeds ? FontWeight.w500 : FontWeight.w400,
                        color: _exceeds ? error : V2Colors.detail,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _label(strings['walletBankOrWallet']),
                    _bankField(strings),
                    const SizedBox(height: 24),
                    _label(strings['walletAccountNumber']),
                    TextFormField(
                      controller: _account,
                      keyboardType: TextInputType.text,
                      textDirection: TextDirection.ltr,
                      style: inputStyle,
                      onChanged: (_) => setState(() {}),
                      decoration: _decoration(
                        context,
                        strings['walletAccountNumberHint'],
                      ),
                      validator: (value) => (value?.trim().length ?? 0) < 5
                          ? strings['walletInvalidAccount']
                          : null,
                    ),
                    const SizedBox(height: 24),
                    _label(strings['walletAccountHolder']),
                    TextFormField(
                      controller: _accountName,
                      textCapitalization: TextCapitalization.words,
                      style: inputStyle,
                      decoration: _decoration(
                        context,
                        strings['walletAccountHolderHint'],
                      ),
                      validator: (value) => (value?.trim().length ?? 0) < 2
                          ? strings['walletAccountHolderRequired']
                          : null,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      strings['walletWithdrawalReserveHint'],
                      style: v2Type(13, 18, color: V2Colors.detail),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: V2Colors.surface,
            border: Border(top: BorderSide(color: V2Colors.separator)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: V2PrimaryButton(
              label:
                  strings[_submitting
                      ? 'walletSubmittingWithdrawal'
                      : 'walletRequestWithdrawal'],
              onPressed: (_submitting || _amountValue <= 0) ? null : _submit,
              leading: _submitting
                  ? const SizedBox.square(
                      dimension: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: V2Colors.detail,
                      ),
                    )
                  : V2Artwork(
                      'profile_outbound',
                      width: 17,
                      tint: _amountValue <= 0
                          ? V2Colors.detail
                          : V2Colors.surface,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BankSheet extends StatefulWidget {
  const _BankSheet({required this.banks, required this.selected});
  final List<String> banks;
  final String? selected;

  @override
  State<_BankSheet> createState() => _BankSheetState();
}

class _BankSheetState extends State<_BankSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final q = _query.trim().toLowerCase();
    final banks = widget.banks
        .where((b) => q.isEmpty || b.toLowerCase().contains(q))
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: V2SheetSurface(
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .7,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Text(
                          strings['walletSelectBank'],
                          style: v2Type(20, 26, weight: FontWeight.w500),
                        ),
                      ),
                      V2IconAction(
                        label: strings['cancel'],
                        onPressed: () => Navigator.pop(context),
                        fill: V2Colors.field,
                        visualSize: 36,
                        art: const V2Artwork('auth_close', width: 16),
                      ),
                    ],
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: V2Colors.field,
                      borderRadius: BorderRadius.circular(V2Metrics.pill),
                    ),
                    child: Row(
                      children: [
                        const Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: 14,
                            end: 8,
                          ),
                          child: V2Artwork('discovery_search', width: 20),
                        ),
                        Expanded(
                          child: V2Field(
                            onChanged: (v) => setState(() => _query = v),
                            hint: strings['walletSearchBank'],
                            semanticLabel: strings['walletSearchBank'],
                            padding: const EdgeInsetsDirectional.only(
                              end: 12,
                              top: 13,
                              bottom: 13,
                            ),
                            style: v2Type(15, 21),
                            placeholderStyle: v2Type(
                              14,
                              20,
                              color: V2Colors.detail,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: banks.isEmpty
                        ? Center(
                            child: Text(
                              strings['walletNoBank'],
                              textAlign: TextAlign.center,
                              style: v2Type(14, 20, color: V2Colors.detail),
                            ),
                          )
                        : ListView.separated(
                            itemCount: banks.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: V2Colors.separator),
                            itemBuilder: (context, i) {
                              final bank = banks[i];
                              final selected = bank == widget.selected;
                              return V2Tap(
                                label: bank,
                                radius: V2Metrics.fieldRadius,
                                selected: selected,
                                onTap: () => Navigator.pop(context, bank),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: V2Metrics.touch,
                                  ),
                                  child: Row(
                                    spacing: 8,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          bank,
                                          style: v2Type(
                                            15,
                                            21,
                                            weight: selected
                                                ? FontWeight.w500
                                                : FontWeight.w400,
                                          ),
                                        ),
                                      ),
                                      if (selected)
                                        const V2Artwork(
                                          'onboarding_gender_check',
                                          width: 20,
                                          tint: V2Colors.ink,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/discovery.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/profile.dart';
import 'package:darmaan/presentation/home/wallet/repository/manual_top_up_repository.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';

class ManualTransferPaymentScreen extends StatefulWidget {
  const ManualTransferPaymentScreen({super.key, this.pickReceipt});

  final Future<XFile?> Function(ImageSource source)? pickReceipt;

  @override
  State<ManualTransferPaymentScreen> createState() =>
      _ManualTransferPaymentScreenState();
}

class _ManualTransferPaymentScreenState
    extends State<ManualTransferPaymentScreen> {
  final ManualTopUpRepository _manualRepository = ManualTopUpRepository();
  final ImagePicker _picker = ImagePicker();

  bool _submitting = false;
  late Future<List<ManualPaymentAccount>> _accounts;
  String _country = 'PK';
  ManualPaymentAccount? _account;
  File? _receiptFile;
  String? _uploadedReceiptPath;

  @override
  void initState() {
    super.initState();
    _accounts = _manualRepository.getPaymentAccounts();
  }

  void _selectCountry(String country) {
    if (_submitting || country == _country) return;
    setState(() {
      _country = country;
      _account = null;
    });
  }

  Future<void> _copy(String value, String message) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
    }
  }

  Future<void> _chooseReceiptSource(V2Strings strings) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      isScrollControlled: true,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: V2SheetSurface(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(V2Metrics.edge),
                child: Builder(
                  builder: (sheetContext) {
                    final strings = V2Strings.of(sheetContext);
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          strings['walletUploadReceipt'],
                          style: v2Type(20, 26, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 10),
                        for (final (label, icon, value) in [
                          ('camera', 'attachment_camera', ImageSource.camera),
                          (
                            'gallery',
                            'attachment_gallery',
                            ImageSource.gallery,
                          ),
                        ])
                          V2ProfileDestination(
                            title: strings[label],
                            description: '',
                            icon: V2Artwork(
                              icon,
                              width: 22,
                              tint: V2Colors.ink,
                            ),
                            onTap: () => Navigator.pop(sheetContext, value),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    await _pickReceipt(source, strings);
  }

  Future<void> _pickReceipt(ImageSource source, V2Strings strings) async {
    try {
      final pickedFile =
          await (widget.pickReceipt?.call(source) ??
              _picker.pickImage(source: source, imageQuality: 90));
      if (pickedFile == null || !mounted) return;
      setState(() {
        _receiptFile = File(pickedFile.path);
        _uploadedReceiptPath = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(strings['walletReceiptSelectError']),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _submitReceipt(V2Strings strings) async {
    final receipt = _receiptFile;
    final account = _account;
    if (receipt == null || account == null || _submitting) return;

    setState(() => _submitting = true);
    try {
      final receiptPath = _uploadedReceiptPath ??= await _manualRepository
          .uploadReceipt(receipt);
      await _manualRepository.createTopUp(
        receiptPath: receiptPath,
        accountCode: account.code,
      );
      if (!mounted) return;
      setState(() => _receiptFile = null);
      await _showSuccessDialog();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(strings['walletReceiptSubmitError']),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showSuccessDialog() => showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: V2AuthSheet.scrim,
    builder: (_) => V2Localized(
      child: V2Surface(
        child: Builder(
          builder: (dialogContext) {
            final strings = V2Strings.of(dialogContext);
            return PopScope(
              canPop: false,
              child: Dialog(
                backgroundColor: V2Colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(V2Metrics.edge),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      const Center(
                        child: V2Artwork(
                          'connected_check',
                          width: 38,
                          tint: V2Colors.ink,
                        ),
                      ),
                      Text(
                        strings['walletReceiptSubmitted'],
                        textAlign: TextAlign.center,
                        style: v2Type(20, 26, weight: FontWeight.w500),
                      ),
                      Text(
                        strings['walletReviewReceipt'],
                        textAlign: TextAlign.center,
                        style: v2Type(14, 20, color: V2Colors.detail),
                      ),
                      V2PrimaryButton(
                        label: strings['done'],
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          Navigator.pop(context, true);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _buildPayment)),
  );

  Widget _buildPayment(BuildContext context) {
    final strings = V2Strings.of(context);
    final receipt = _receiptFile;
    final account = _account;
    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            V2AccountBar(
              title: strings['consultWalletAdd'],
              backLabel: strings['back'],
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(V2Metrics.edge),
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (code, label) in [
                        ('PK', 'walletPakistan'),
                        ('IR', 'walletIran'),
                      ])
                        V2FilterChip(
                          label: strings[label],
                          minimumWidth: 100,
                          selected: _country == code,
                          neutralSelection: true,
                          onPressed: () => _selectCountry(code),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FutureBuilder<List<ManualPaymentAccount>>(
                    future: _accounts,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: V2Colors.detail,
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return V2PrimaryButton(
                          label: strings['retry'],
                          fill: V2Colors.field,
                          foreground: V2Colors.ink,
                          onPressed: () => setState(
                            () => _accounts = _manualRepository
                                .getPaymentAccounts(),
                          ),
                        );
                      }
                      final choices = snapshot.data!.where(
                        (item) => item.country == _country,
                      );
                      if (choices.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            strings['walletTransfersUnavailable'],
                            style: v2Type(15, 21, color: V2Colors.detail),
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final choice in choices) ...[
                            V2Tap(
                              selected: choice.code == account?.code,
                              onTap: _submitting
                                  ? null
                                  : () => setState(() => _account = choice),
                              radius: 14,
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: _PaymentLogo(choice),
                                title: Text(
                                  strings[ManualPaymentAccount.labelKey(
                                    choice.code,
                                  )!],
                                  style: v2Type(
                                    16,
                                    22,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                                trailing: Icon(
                                  choice.code == account?.code
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  color: choice.code == account?.code
                                      ? V2Colors.ink
                                      : V2Colors.muted,
                                  size: 20,
                                ),
                              ),
                            ),
                            if (choice.code == account?.code)
                              _accountDetails(context, choice, strings),
                          ],
                        ],
                      );
                    },
                  ),
                  if (account != null) ...[
                    const SizedBox(height: 16),
                    V2ProfileDestination(
                      title:
                          strings[receipt == null
                              ? 'walletUploadReceipt'
                              : 'walletReceiptAdded'],
                      description:
                          strings[receipt == null
                              ? 'walletReceiptHint'
                              : 'walletReplaceReceipt'],
                      icon: V2Artwork(
                        receipt == null ? 'onboarding_upload' : 'profile_edit',
                        width: 22,
                        tint: V2Colors.ink,
                      ),
                      onTap: _submitting
                          ? null
                          : () => _chooseReceiptSource(strings),
                    ),
                    if (receipt != null)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        decoration: BoxDecoration(
                          color: V2Colors.neutral,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.file(
                          receipt,
                          height: 148,
                          fit: BoxFit.contain,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      strings['walletReviewReceipt'],
                      style: v2Type(13, 19, color: V2Colors.detail),
                    ),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: V2PrimaryButton(
                  label:
                      strings[_submitting
                          ? 'walletSubmitting'
                          : 'walletSubmitReceipt'],
                  onPressed: account == null || receipt == null || _submitting
                      ? null
                      : () => _submitReceipt(strings),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _accountDetails(
    BuildContext context,
    ManualPaymentAccount account,
    V2Strings strings,
  ) {
    final holder = v2LanguageCode(context) == 'fa'
        ? account.persianHolder ?? account.holder
        : account.holder;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: V2Colors.field,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Text(
              strings['walletAccountHolder'],
              style: v2Type(12, 17, color: V2Colors.detail),
            ),
            Text(holder, style: v2Type(16, 22, weight: FontWeight.w500)),
            for (final field in account.fields)
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings[switch (field.key) {
                            'iban' => 'walletIban',
                            'sheba' => 'walletSheba',
                            'card_number' => 'walletCardNumber',
                            _ => 'walletAccountNumber',
                          }],
                          style: v2Type(12, 17, color: V2Colors.detail),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            field.value,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            style: v2Type(15, 21, weight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: strings['walletCopyDetails'],
                    onPressed: () =>
                        _copy(field.value, strings['walletDetailsCopied']),
                    icon: const Icon(
                      Icons.content_copy,
                      size: 19,
                      color: V2Colors.ink,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentLogo extends StatelessWidget {
  const _PaymentLogo(this.account);

  final ManualPaymentAccount account;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(Icons.account_balance, size: 22, color: V2Colors.ink);
    final localLogo = Image.asset(
      'assets/images/branding/payment_${account.code}.png',
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
    final remoteLogo = Uri.tryParse(account.logoUrl ?? '');
    return Container(
      height: 42,
      width: 49,
      decoration: BoxDecoration(
        color: V2Colors.field,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(6),
      child:
          remoteLogo != null &&
              remoteLogo.scheme == 'https' &&
              remoteLogo.host.isNotEmpty
          ? Image.network(
              remoteLogo.toString(),
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => localLogo,
            )
          : localLogo,
    );
  }
}

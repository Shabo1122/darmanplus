import 'dart:io';

import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/profile.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/presentation/home/wallet/repository/manual_top_up_repository.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class JazzCashPaymentScreen extends StatefulWidget {
  const JazzCashPaymentScreen({super.key, this.pickReceipt});

  final Future<XFile?> Function(ImageSource source)? pickReceipt;

  @override
  State<JazzCashPaymentScreen> createState() => _JazzCashPaymentScreenState();
}

class _JazzCashPaymentScreenState extends State<JazzCashPaymentScreen> {
  final ManualTopUpRepository _manualRepository = ManualTopUpRepository();
  final ImagePicker _picker = ImagePicker();

  static const String businessName = 'FindUs';
  static const String jazzCashLogoAsset =
      'assets/images/branding/jazzcash_icon.png';

  bool _submitting = false;
  bool _savingQr = false;
  bool _qrLoading = true;
  String? _qrUrl;
  String? _qrError;
  File? _receiptFile;

  @override
  void initState() {
    super.initState();
    _loadQrCode();
  }

  Future<void> _loadQrCode() async {
    setState(() {
      _qrLoading = true;
      _qrError = null;
      _qrUrl = null;
    });
    try {
      final url = await _manualRepository.getPaymentQrUrl();
      if (mounted) setState(() => _qrUrl = url);
    } catch (error) {
      if (mounted) setState(() => _qrError = AppErrorMessage.from(error));
    } finally {
      if (mounted) setState(() => _qrLoading = false);
    }
  }

  Future<void> _saveQrCode() async {
    if (_savingQr) return;
    setState(() => _savingQr = true);
    try {
      var allowed = await Gal.hasAccess();
      if (!allowed) allowed = await Gal.requestAccess();
      if (!allowed) throw Exception('Gallery permission was not allowed.');

      final qrUrl = _qrUrl;
      if (qrUrl == null) throw Exception('Payment QR is not available.');
      final request = await HttpClient().getUrl(Uri.parse(qrUrl));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Payment QR could not be downloaded.');
      }
      final bytes = await response.fold<List<int>>(
        <int>[],
        (all, chunk) => all..addAll(chunk),
      );
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/darman-jazzcash-qr.jpg');
      await file.writeAsBytes(bytes, flush: true);
      await Gal.putImage(file.path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('QR code saved to your gallery.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppErrorMessage.from(error))));
    } finally {
      if (mounted) setState(() => _savingQr = false);
    }
  }

  Future<void> _chooseReceiptSource() async {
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
    await _pickReceipt(source);
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final pickedFile =
          await (widget.pickReceipt?.call(source) ??
              _picker.pickImage(source: source, imageQuality: 90));
      if (pickedFile == null || !mounted) return;
      setState(() => _receiptFile = File(pickedFile.path));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to select receipt'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _submitReceipt() async {
    final receipt = _receiptFile;
    if (receipt == null || _submitting) return;

    setState(() => _submitting = true);
    try {
      await _manualRepository.submitReceipt(receipt: receipt);
      if (!mounted) return;
      setState(() => _receiptFile = null);
      await _showSuccessDialog();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorMessage.from(
              error,
              fallback: 'Payment receipt could not be submitted.',
            ),
          ),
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
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: V2Colors.neutral,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [
                        Row(
                          spacing: 9,
                          children: [
                            Image.asset(
                              jazzCashLogoAsset,
                              width: 30,
                              height: 30,
                              excludeFromSemantics: true,
                            ),
                            Expanded(
                              child: Text(
                                strings['walletPayWithJazzCash'],
                                style: v2Type(18, 24, weight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          strings['walletScanQr'],
                          style: v2Type(14, 20, color: V2Colors.detail),
                        ),
                        Center(
                          child: Container(
                            width: 220,
                            constraints: const BoxConstraints(minHeight: 220),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: V2Colors.surface,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: _buildQr(strings),
                          ),
                        ),
                        Text(
                          businessName,
                          textAlign: TextAlign.center,
                          style: v2Type(14, 20, weight: FontWeight.w500),
                        ),
                        V2PrimaryButton(
                          label:
                              strings[_savingQr
                                  ? 'walletSavingQr'
                                  : 'walletSaveQr'],
                          onPressed: _savingQr || _qrUrl == null
                              ? null
                              : _saveQrCode,
                          fill: V2Colors.surface,
                          foreground: V2Colors.ink,
                          leading: const Icon(
                            Icons.download_rounded,
                            size: 18,
                            color: V2Colors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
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
                    onTap: _submitting ? null : _chooseReceiptSource,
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
                  onPressed: receipt == null || _submitting
                      ? null
                      : _submitReceipt,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQr(V2Strings strings) {
    if (_qrLoading) {
      return const CircularProgressIndicator(color: V2Colors.detail);
    }
    final url = _qrUrl;
    if (url == null) return _qrUnavailable(strings, _qrError);
    return Image.network(
      url,
      width: 200,
      height: 200,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: strings['walletPaymentQr'],
      errorBuilder: (_, __, ___) => _qrUnavailable(strings, null),
    );
  }

  Widget _qrUnavailable(V2Strings strings, String? message) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [
      Text(
        message ?? strings['walletQrUnavailable'],
        textAlign: TextAlign.center,
        style: v2Type(13, 19, color: V2Colors.detail),
      ),
      V2PrimaryButton(
        label: strings['retry'],
        onPressed: _loadQrCode,
        fill: V2Colors.field,
        foreground: V2Colors.ink,
      ),
    ],
  );
}

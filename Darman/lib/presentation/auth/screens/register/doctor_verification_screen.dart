import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/widgets/auth_customer_care_button.dart';
import 'package:flutter/material.dart';

class DoctorVerificationPendingScreen extends StatefulWidget {
  const DoctorVerificationPendingScreen({
    super.key,
    this.showSubmissionReceipt = false,
  });

  final bool showSubmissionReceipt;

  @override
  State<DoctorVerificationPendingScreen> createState() =>
      _DoctorVerificationPendingScreenState();
}

class _DoctorVerificationPendingScreenState
    extends State<DoctorVerificationPendingScreen> {
  late bool _receiptVisible = widget.showSubmissionReceipt;

  @override
  void initState() {
    super.initState();
    if (_receiptVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showReceipt();
      });
    }
  }

  Future<void> _showReceipt() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: V2Colors.ink.withValues(alpha: .28),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => V2Localized(
        child: Builder(
          builder: (context) {
            final strings = V2Strings.of(context);
            void dismiss() => Navigator.of(sheetContext).pop();
            return V2SheetSurface(
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 283),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        V2AuthSheetHeading(
                          title: strings['verificationPending'],
                          closeLabel: strings['cancel'],
                          onClose: dismiss,
                          contentSpacing: 20,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                          child: Column(
                            children: [
                              Row(
                                spacing: 13,
                                children: [
                                  const V2Artwork(
                                    'doctor_receipt_clock',
                                    width: 26,
                                  ),
                                  Expanded(
                                    child: Text(
                                      strings['documentsReceived'],
                                      style: _reviewDetail,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 73),
                              V2PrimaryButton(
                                label: strings['done'],
                                onPressed: dismiss,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (mounted) setState(() => _receiptVisible = false);
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(
      child: Builder(
        builder: (context) {
          final strings = V2Strings.of(context);
          return Scaffold(
            floatingActionButton: const AuthCustomerCareButton(),
            floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
            body: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 15, 24, 20),
                    child: Text(
                      strings[_receiptVisible ? 'profile' : 'verification'],
                      style: _reviewTitle(20, 26),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: V2Colors.sheetSeparator,
                  ),
                  if (!_receiptVisible)
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, viewport) => SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            viewport.maxHeight * 173 / 704,
                            24,
                            24,
                          ),
                          child: Column(
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: V2Colors.neutral,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const SizedBox.square(
                                  dimension: 58,
                                  child: Center(
                                    child: V2Artwork(
                                      'doctor_review_clock',
                                      width: 28,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                              Text(
                                strings['applicationUnderReview'],
                                textAlign: TextAlign.center,
                                style: _reviewTitle(25, 34),
                              ),
                              const SizedBox(height: 13),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 280,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      strings['verificationDetails'],
                                      textAlign: TextAlign.center,
                                      style: _reviewDetail,
                                    ),
                                    const SizedBox(height: 28),
                                    Text(
                                      strings['doctorToolsAfterApproval'],
                                      textAlign: TextAlign.center,
                                      style: _reviewDetail,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

TextStyle _reviewTitle(double size, double lineHeight) => v2Type(
  size,
  lineHeight,
  weight: FontWeight.w500,
  tracking: -4,
  percent: true,
);

final _reviewDetail = v2Type(
  15,
  21,
  tracking: -1,
  percent: true,
  color: V2Colors.ink.withValues(alpha: .69),
);

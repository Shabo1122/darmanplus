part of 'wallet_transactions_screen.dart';

class V2GuestWallet extends StatelessWidget {
  const V2GuestWallet({super.key, required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WalletHeading(strings['wallet']),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(V2Metrics.edge),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 22,
                children: [
                  V2GuestProfilePrompt(
                    title: strings['walletGuestTitle'],
                    description: strings['walletGuestDescription'],
                    icon: V2Artwork(
                      'consult_wallet',
                      width: 30,
                      tint: V2Colors.strongInk,
                    ),
                    iconFill: V2Colors.field,
                  ),
                  SizedBox(
                    width: 174,
                    child: V2PrimaryButton(
                      label: strings['signIn'],
                      onPressed: onLogin,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WalletHeading extends StatelessWidget {
  const _WalletHeading(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 14),
    child: Text(label, style: v2Type(22, 28, weight: FontWeight.w500)),
  );
}

class _WalletBalanceCard extends StatelessWidget {
  const _WalletBalanceCard({
    required this.summary,
    required this.isDoctor,
    required this.onAction,
  });
  final WalletSummaryModel summary;
  final bool isDoctor;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final action = V2PrimaryButton(
      label: strings[isDoctor ? 'walletWithdraw' : 'consultWalletAdd'],
      leading: V2Artwork(
        isDoctor ? 'profile_outbound' : 'consult_add',
        width: 16,
        tint: V2Colors.surface,
      ),
      onPressed: onAction,
    );
    final balance = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: V2Colors.field,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 10,
            children: [
              const _WalletIcon('consult_wallet', fill: V2Colors.surface),
              Expanded(
                child: Text(
                  strings['walletAvailable'],
                  style: v2Type(14, 20, color: V2Colors.detail),
                ),
              ),
            ],
          ),
          Text(
            _walletAmount(context, summary.balance, isDoctor: isDoctor),
            textDirection: isDoctor && usesPersian(context)
                ? TextDirection.rtl
                : TextDirection.ltr,
            textAlign: Directionality.of(context) == TextDirection.rtl
                ? TextAlign.right
                : TextAlign.left,
            style: v2Type(29, 36, weight: FontWeight.w500),
          ),
          if (summary.reservedBalance > 0)
            _WalletDetail(
              label:
                  strings[isDoctor
                      ? 'walletReservedBalance'
                      : 'walletReserved'],
              value: _walletAmount(
                context,
                summary.reservedBalance,
                isDoctor: isDoctor,
              ),
            ),
          if (summary.recoveryDue > 0)
            _WalletDetail(
              label: strings['walletRecoveryDue'],
              value: _walletAmount(
                context,
                summary.recoveryDue,
                isDoctor: isDoctor,
              ),
              color: const Color(0xffa03027),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [balance, action],
    );
  }
}

class _WalletIcon extends StatelessWidget {
  const _WalletIcon(this.art, {this.fill = V2Colors.field});

  final String art;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(13),
    ),
    child: V2Artwork(art, width: 22, tint: V2Colors.strongInk),
  );
}

class _WalletTransactionGroup extends StatelessWidget {
  const _WalletTransactionGroup({required this.date, required this.items});
  final DateTime date;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final dateLabel = date == today
        ? strings['today']
        : date == yesterday
        ? strings['yesterday']
        : MaterialLocalizations.of(context).formatMediumDate(date);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(dateLabel, style: v2Type(13, 18, color: V2Colors.detail)),
          const SizedBox(height: 4),
          ...items,
        ],
      ),
    );
  }
}

class _WalletTransactionTile extends StatelessWidget {
  const _WalletTransactionTile({
    required this.art,
    required this.title,
    required this.description,
    required this.createdAt,
    required this.trailing,
    this.trailingDirection,
    required this.onTap,
  });
  final String art;
  final String title;
  final String description;
  final DateTime createdAt;
  final String trailing;
  final TextDirection? trailingDirection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(createdAt.toLocal()));
    return Column(
      children: [
        V2Tap(
          onTap: onTap,
          radius: 12,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              spacing: 10,
              children: [
                _WalletIcon(art),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: v2Type(15, 20, weight: FontWeight.w500),
                      ),
                      if (description.isNotEmpty)
                        Text(
                          description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: v2Type(13, 18, color: V2Colors.detail),
                        ),
                      Text(time, style: v2Type(12, 16, color: V2Colors.detail)),
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: Text(
                    trailing,
                    textAlign: TextAlign.end,
                    textDirection: trailingDirection,
                    style: v2Type(14, 19, weight: FontWeight.w500),
                  ),
                ),
                const V2Artwork('profile_next', width: 14, directional: true),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: V2Colors.separator),
      ],
    );
  }
}

class _WalletTransactionReceipt extends StatelessWidget {
  const _WalletTransactionReceipt({
    required this.transaction,
    required this.isDoctor,
    this.approvedRequest,
  });
  final WalletTransactionModel transaction;
  final bool isDoctor;
  final ManualTopUpRequest? approvedRequest;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final description = transaction.description.trim();
    final counterpart = transaction.counterpartName?.trim();
    final booking = transaction.bookingId?.trim();
    final counterpartLabel = switch (transaction.type) {
      WalletTransactionType.consultationPayment ||
      WalletTransactionType.consultationRefund => strings['walletDoctor'],
      WalletTransactionType.doctorEarning ||
      WalletTransactionType.doctorRefundDebit when isDoctor =>
        strings['walletPatient'],
      _ => null,
    };
    return _WalletActivityReceipt(
      art: _walletTransactionIcon(transaction),
      heading: _walletTransactionAmount(
        context,
        transaction,
        isDoctor: isDoctor,
      ),
      headingDirection: isDoctor && usesPersian(context)
          ? TextDirection.rtl
          : TextDirection.ltr,
      subtitle: isDoctor
          ? strings[transaction.isCredit
                ? 'walletMoneyReceived'
                : 'walletMoneyPaid']
          : _transactionTitle(context, transaction.type, isDoctor: isDoctor),
      details: [
        if (isDoctor)
          _WalletDetail(
            label: strings['walletType'],
            value: _transactionTitle(
              context,
              transaction.type,
              isDoctor: isDoctor,
            ),
          ),
        if (counterpartLabel != null &&
            counterpart != null &&
            counterpart.isNotEmpty)
          _WalletDetail(label: counterpartLabel, value: counterpart),
        if (description.isNotEmpty)
          _WalletDetail(label: strings['walletDetails'], value: description),
        if (approvedRequest case final request?) ...[
          _WalletDetail(
            label: strings['walletPaymentMethod'],
            value: _topUpProvider(strings, request),
          ),
          _WalletDetail(
            label: strings['walletTopUpStatus'],
            value: strings['walletRequestApproved'],
          ),
        ],
        if (isDoctor && transaction.type == WalletTransactionType.doctorEarning)
          ..._doctorEarningDetails(context, transaction, strings),
        _WalletDetail(
          label: strings['walletDate'],
          value: _walletActivityDate(context, transaction.createdAt),
        ),
        if (transaction.balanceAfter case final balance?)
          _WalletDetail(
            label: strings['walletBalanceAfter'],
            value: _walletAmount(context, balance, isDoctor: isDoctor),
          ),
        if (transaction.reservedBalanceAfter case final reserved?)
          _WalletDetail(
            label: strings['walletReservedAfter'],
            value: _walletAmount(context, reserved, isDoctor: isDoctor),
          ),
        if (booking != null && booking.isNotEmpty)
          _WalletDetail(
            label: strings['walletBookingReference'],
            value: _walletShortReference(booking),
          ),
        _WalletDetail(
          label: strings['walletTransactionId'],
          value: _walletShortReference(transaction.id),
        ),
      ],
    );
  }
}

class _WalletActivityReceipt extends StatelessWidget {
  const _WalletActivityReceipt({
    required this.art,
    required this.heading,
    required this.subtitle,
    required this.details,
    this.headingDirection,
  });

  final String art;
  final String heading;
  final String subtitle;
  final List<Widget> details;
  final TextDirection? headingDirection;

  @override
  Widget build(BuildContext context) => V2SheetSurface(
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(V2Metrics.edge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Center(child: _WalletIcon(art)),
            Text(
              heading,
              textAlign: TextAlign.center,
              textDirection: headingDirection,
              style: v2Type(25, 32, weight: FontWeight.w500),
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: v2Type(15, 21, color: V2Colors.detail),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: V2Colors.neutral,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(spacing: 12, children: details),
            ),
            V2PrimaryButton(
              label: V2Strings.of(context)['done'],
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
}

class _WalletDetail extends StatelessWidget {
  const _WalletDetail({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Expanded(
        child: Text(
          label,
          style: v2Type(13, 18, color: color ?? V2Colors.detail),
        ),
      ),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: v2Type(13, 18, weight: FontWeight.w500, color: color),
        ),
      ),
    ],
  );
}

List<Widget> _doctorEarningDetails(
  BuildContext context,
  WalletTransactionModel transaction,
  V2Strings strings,
) {
  final grossFee = (transaction.metadata['gross_fee'] as num?)?.toDouble();
  final commission = (transaction.metadata['commission'] as num?)?.toDouble();
  final commissionRate =
      (transaction.metadata['commission_rate'] as num?)?.toDouble() ??
      (grossFee != null && grossFee > 0 && commission != null
          ? commission / grossFee
          : null);

  final percent = commissionRate == null
      ? null
      : localizeAmountInput(
          (commissionRate * 100).toStringAsFixed(0),
          persian: usesPersian(context),
        );
  final percentSign = usesPersian(context) ? '٪' : '%';

  return [
    if (grossFee != null)
      _WalletDetail(
        label: strings['walletConsultationFee'],
        value: formatPkr(context, grossFee, decimals: 2),
      ),
    if (commission != null)
      _WalletDetail(
        label: strings['walletCommission'],
        value: [
          if (percent != null) '$percent$percentSign',
          formatPkr(context, commission, decimals: 2),
        ].join(' • '),
      ),
    _WalletDetail(
      label: strings['walletEarned'],
      value: formatPkr(context, transaction.absoluteAmount, decimals: 2),
    ),
  ];
}

String _walletAmount(
  BuildContext context,
  double amount, {
  required bool isDoctor,
}) => isDoctor
    ? formatPkr(context, amount, decimals: 2)
    : 'Rs. ${NumberFormat('#,##0.00', 'en').format(amount)}';

String _walletTransactionAmount(
  BuildContext context,
  WalletTransactionModel transaction, {
  required bool isDoctor,
}) {
  final amount = _walletAmount(
    context,
    transaction.absoluteAmount,
    isDoctor: isDoctor,
  );
  final sign = transaction.isCredit ? '+' : '-';
  return '$sign $amount';
}

String _walletTransactionIcon(WalletTransactionModel transaction) =>
    switch (transaction.type) {
      WalletTransactionType.walletTopUp => 'consult_add',
      WalletTransactionType.consultationPayment ||
      WalletTransactionType.consultationRefund => 'doctors',
      _ => 'consult_fee',
    };

String _walletActivityDate(BuildContext context, DateTime createdAt) {
  final localizations = MaterialLocalizations.of(context);
  final date = createdAt.toLocal();
  return '${localizations.formatMediumDate(date)} · '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}

String _topUpProvider(V2Strings strings, ManualTopUpRequest request) =>
    strings[ManualPaymentAccount.labelKey(request.accountCode) ??
        (request.accountCode == null
            ? 'walletLegacyJazzcash'
            : 'walletBankOrWallet')];

class _PatientTopUpRow extends StatelessWidget {
  const _PatientTopUpRow(this.request);

  final ManualTopUpRequest request;

  String _status(V2Strings strings) =>
      strings[switch (request.status) {
        'failed' || 'rejected' => 'walletRequestRejected',
        'succeeded' || 'verified' => 'walletRequestApproved',
        'expired' => 'walletRequestExpired',
        'reversed' => 'walletTxReversal',
        _ => 'walletRequestPending',
      }];

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return _WalletTransactionTile(
      art: 'consult_add',
      title: strings['walletTopUpRequest'],
      description: _topUpProvider(strings, request),
      createdAt: request.createdAt,
      trailing: _status(strings),
      onTap: () => _showWalletActivityReceipt(context, _receipt),
    );
  }

  Widget _receipt(BuildContext context) {
    final strings = V2Strings.of(context);
    return _WalletActivityReceipt(
      art: 'consult_add',
      heading: strings['walletTopUpRequest'],
      subtitle: _status(strings),
      details: [
        _WalletDetail(
          label: strings['walletPaymentMethod'],
          value: _topUpProvider(strings, request),
        ),
        _WalletDetail(
          label: strings['walletDate'],
          value: _walletActivityDate(context, request.createdAt),
        ),
        if (request.amount case final amount?)
          _WalletDetail(
            label:
                strings[request.isApproved
                    ? 'walletTopUpCredit'
                    : 'walletWithdrawalAmount'],
            value: formatPkr(context, amount, decimals: 2),
          ),
        if (request.id case final id?)
          _WalletDetail(
            label: strings['walletTopUpRequestId'],
            value: _walletShortReference(id),
          ),
      ],
    );
  }
}

void _showWalletActivityReceipt(BuildContext context, WidgetBuilder builder) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    isScrollControlled: true,
    barrierColor: V2AuthSheet.scrim,
    builder: (_) => V2Localized(
      child: V2Surface(child: Builder(builder: builder)),
    ),
  );
}

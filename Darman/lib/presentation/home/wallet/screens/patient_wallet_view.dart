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
  const _WalletTransactionGroup({
    required this.date,
    required this.items,
    required this.isDoctor,
  });
  final DateTime date;
  final List<WalletTransactionModel> items;
  final bool isDoctor;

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
          for (final item in items)
            _TransactionRow(transaction: item, isDoctor: isDoctor),
        ],
      ),
    );
  }
}

class _WalletTransactionTile extends StatelessWidget {
  const _WalletTransactionTile({
    required this.transaction,
    required this.description,
    required this.isDoctor,
    required this.onTap,
  });
  final WalletTransactionModel transaction;
  final String description;
  final bool isDoctor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final time = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(transaction.createdAt.toLocal()));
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
                _WalletIcon(_walletTransactionIcon(transaction)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        _transactionTitle(
                          context,
                          transaction.type,
                          isDoctor: isDoctor,
                        ),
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
                    _walletTransactionAmount(
                      context,
                      transaction,
                      isDoctor: isDoctor,
                    ),
                    textAlign: TextAlign.end,
                    textDirection: isDoctor && usesPersian(context)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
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
  });
  final WalletTransactionModel transaction;
  final bool isDoctor;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final localizations = MaterialLocalizations.of(context);
    final date = transaction.createdAt.toLocal();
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
    return V2SheetSurface(
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(V2Metrics.edge),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Center(child: _WalletIcon(_walletTransactionIcon(transaction))),
              Text(
                _walletTransactionAmount(
                  context,
                  transaction,
                  isDoctor: isDoctor,
                ),
                textAlign: TextAlign.center,
                textDirection: isDoctor && usesPersian(context)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: v2Type(25, 32, weight: FontWeight.w500),
              ),
              Text(
                isDoctor
                    ? strings[transaction.isCredit
                          ? 'walletMoneyReceived'
                          : 'walletMoneyPaid']
                    : _transactionTitle(
                        context,
                        transaction.type,
                        isDoctor: isDoctor,
                      ),
                textAlign: TextAlign.center,
                style: v2Type(15, 21, color: V2Colors.detail),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: V2Colors.neutral,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  spacing: 12,
                  children: [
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
                      _WalletDetail(
                        label: counterpartLabel,
                        value: counterpart,
                      ),
                    if (description.isNotEmpty)
                      _WalletDetail(
                        label: strings['walletDetails'],
                        value: description,
                      ),
                    if (isDoctor &&
                        transaction.type == WalletTransactionType.doctorEarning)
                      ..._doctorEarningDetails(context, transaction, strings),
                    _WalletDetail(
                      label: strings['walletDate'],
                      value:
                          '${localizations.formatMediumDate(date)} · '
                          '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                    ),
                    if (transaction.balanceAfter case final balance?)
                      _WalletDetail(
                        label: strings['walletBalanceAfter'],
                        value: _walletAmount(
                          context,
                          balance,
                          isDoctor: isDoctor,
                        ),
                      ),
                    if (transaction.reservedBalanceAfter case final reserved?)
                      _WalletDetail(
                        label: strings['walletReservedAfter'],
                        value: _walletAmount(
                          context,
                          reserved,
                          isDoctor: isDoctor,
                        ),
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
                ),
              ),
              V2PrimaryButton(
                label: strings['done'],
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
          : 0.25);

  final percent = localizeAmountInput(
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
    _WalletDetail(
      label: strings['walletCommission'],
      value:
          '$percent$percentSign • '
          '${formatPkr(context, commission ?? ((grossFee ?? 0) * commissionRate), decimals: 2)}',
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

class _PatientTopUpHistory extends StatelessWidget {
  const _PatientTopUpHistory({required this.requests});

  final Future<List<ManualTopUpRequest>>? requests;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: requests,
    builder: (context, snapshot) {
      final entries = snapshot.data;
      if (entries == null || entries.isEmpty) return const SizedBox.shrink();
      final strings = V2Strings.of(context);
      final dates = MaterialLocalizations.of(context);
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings['walletRecentRequests'],
              style: v2Type(15, 22, weight: FontWeight.w500),
            ),
            for (final entry in entries)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  strings[ManualPaymentAccount.labelKey(entry.accountCode) ??
                      'walletLegacyJazzcash'],
                ),
                subtitle: Text(
                  '${dates.formatMediumDate(entry.createdAt.toLocal())} · ${strings[switch (entry.status) {
                    'failed' || 'rejected' => 'walletRequestRejected',
                    'succeeded' || 'verified' => 'walletRequestApproved',
                    'expired' => 'walletRequestExpired',
                    _ => 'walletRequestPending',
                  }]}',
                ),
                trailing: entry.amount == null
                    ? null
                    : Text(formatPkr(context, entry.amount!)),
              ),
          ],
        ),
      );
    },
  );
}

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
                    icon: const V2Artwork('consult_wallet', width: 30),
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

class _PatientBalanceCard extends StatelessWidget {
  const _PatientBalanceCard({required this.summary, required this.onAddMoney});
  final WalletSummaryModel summary;
  final VoidCallback onAddMoney;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: V2Colors.paleBlue,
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
            _walletAmount(summary.balance),
            textDirection: TextDirection.ltr,
            textAlign: Directionality.of(context) == TextDirection.rtl
                ? TextAlign.right
                : TextAlign.left,
            style: v2Type(29, 36, weight: FontWeight.w500),
          ),
          if (summary.reservedBalance > 0)
            _WalletDetail(
              label: strings['walletReserved'],
              value: _walletAmount(summary.reservedBalance),
            ),
          if (summary.recoveryDue > 0)
            _WalletDetail(
              label: strings['walletRecoveryDue'],
              value: _walletAmount(summary.recoveryDue),
              color: const Color(0xffa03027),
            ),
          V2PrimaryButton(
            label: strings['consultWalletAdd'],
            leading: const V2Artwork(
              'consult_add',
              width: 16,
              tint: V2Colors.surface,
            ),
            onPressed: onAddMoney,
          ),
        ],
      ),
    );
  }
}

class _WalletIcon extends StatelessWidget {
  const _WalletIcon(this.art, {this.fill = V2Colors.paleBlue});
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
    child: V2Artwork(art, width: 22, tint: V2Colors.brand),
  );
}

class _PatientWalletGroup extends StatelessWidget {
  const _PatientWalletGroup({required this.date, required this.items});
  final DateTime date;
  final List<WalletTransactionModel> items;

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
            _TransactionRow(transaction: item, useV2: true),
        ],
      ),
    );
  }
}

class _PatientTransactionTile extends StatelessWidget {
  const _PatientTransactionTile({
    required this.transaction,
    required this.description,
    required this.onTap,
  });
  final WalletTransactionModel transaction;
  final String description;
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
                        _transactionTitle(transaction.type),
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
                    _walletTransactionAmount(transaction),
                    textAlign: TextAlign.end,
                    textDirection: TextDirection.ltr,
                    style: v2Type(
                      14,
                      19,
                      weight: FontWeight.w500,
                      color: transaction.isCredit
                          ? _walletCredit
                          : V2Colors.ink,
                    ),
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

class _PatientTransactionReceipt extends StatelessWidget {
  const _PatientTransactionReceipt({required this.transaction});
  final WalletTransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final localizations = MaterialLocalizations.of(context);
    final date = transaction.createdAt.toLocal();
    final description = transaction.description.trim();
    final counterpart = transaction.counterpartName?.trim();
    final booking = transaction.bookingId?.trim();
    final doctor =
        transaction.type == WalletTransactionType.consultationPayment ||
        transaction.type == WalletTransactionType.consultationRefund;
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
                _walletTransactionAmount(transaction),
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: v2Type(
                  25,
                  32,
                  weight: FontWeight.w500,
                  color: transaction.isCredit ? _walletCredit : V2Colors.ink,
                ),
              ),
              Text(
                _transactionTitle(transaction.type),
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
                    if (doctor && counterpart != null && counterpart.isNotEmpty)
                      _WalletDetail(
                        label: strings['walletDoctor'],
                        value: counterpart,
                      ),
                    if (description.isNotEmpty)
                      _WalletDetail(
                        label: strings['walletDetails'],
                        value: description,
                      ),
                    _WalletDetail(
                      label: strings['walletDate'],
                      value:
                          '${localizations.formatMediumDate(date)} · '
                          '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                    ),
                    if (transaction.balanceAfter case final balance?)
                      _WalletDetail(
                        label: strings['walletBalanceAfter'],
                        value: _walletAmount(balance),
                      ),
                    if (transaction.reservedBalanceAfter case final reserved?)
                      _WalletDetail(
                        label: strings['walletReservedAfter'],
                        value: _walletAmount(reserved),
                      ),
                    if (booking != null && booking.isNotEmpty)
                      _WalletDetail(
                        label: strings['walletBookingReference'],
                        value: _TransactionDetailsSheet._shortReference(
                          booking,
                        ),
                      ),
                    _WalletDetail(
                      label: strings['walletTransactionId'],
                      value: _TransactionDetailsSheet._shortReference(
                        transaction.id,
                      ),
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

const _walletCredit = Color(0xff16834a);

String _walletAmount(double amount) =>
    'Rs. ${NumberFormat('#,##0.00', 'en').format(amount)}';

String _walletTransactionAmount(WalletTransactionModel transaction) =>
    '${transaction.isCredit ? '+' : '-'} ${_walletAmount(transaction.absoluteAmount)}';

String _walletTransactionIcon(WalletTransactionModel transaction) =>
    switch (transaction.type) {
      WalletTransactionType.walletTopUp => 'consult_add',
      WalletTransactionType.consultationPayment ||
      WalletTransactionType.consultationRefund => 'doctors',
      _ => 'consult_fee',
    };

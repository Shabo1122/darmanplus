import 'package:darmaan/core/models/wallet_summary_model.dart';
import 'package:darmaan/core/models/wallet_transaction_model.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/calendar.dart';
import 'package:darmaan/design_v2/discovery.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/presentation/home/wallet/screens/manual_transfer_payment_screen.dart';
import 'package:darmaan/presentation/home/wallet/repository/wallet_repository.dart';
import 'package:darmaan/presentation/home/wallet/repository/manual_top_up_repository.dart';
import 'package:darmaan/presentation/home/wallet/screens/doctor_withdrawal_screen.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

part 'patient_wallet_view.dart';

enum _TransactionFilter {
  moneyIn,
  moneyOut,
}

enum _EarningsPeriod {
  day,
  week,
  month,
}

class WalletTransactionsScreen extends StatefulWidget {
  const WalletTransactionsScreen({
    super.key,
    this.isDoctor = false,
    this.refreshToken = 0,
    this.embedded = false,
  });

  final bool isDoctor;
  final int refreshToken;
  final bool embedded;

  @override
  State<WalletTransactionsScreen> createState() =>
      _WalletTransactionsScreenState();
}

class _WalletTransactionsScreenState
    extends State<WalletTransactionsScreen> {
  final WalletRepository _repository = WalletRepository();

  late Future<
      ({
        WalletSummaryModel summary,
        List<WalletTransactionModel> items,
      })> _wallet;

  Future<List<ManualTopUpRequest>>? _topUps;

  late _TransactionFilter _filter;

  _EarningsPeriod _earningsPeriod = _EarningsPeriod.month;

  DateTime _earningsDate = DateTime.now();

  @override
  void initState() {
    super.initState();

    _filter = _TransactionFilter.moneyIn;

    _wallet = _load();
    if (!widget.isDoctor) _topUps = ManualTopUpRepository().getMyTopUps().catchError((Object _) => <ManualTopUpRequest>[]);
  }

  @override
  void didUpdateWidget(
    covariant WalletTransactionsScreen oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.refreshToken != widget.refreshToken) {
      _wallet = _load();
      if (!widget.isDoctor) _topUps = ManualTopUpRepository().getMyTopUps().catchError((Object _) => <ManualTopUpRequest>[]);
    }

    if (oldWidget.isDoctor != widget.isDoctor) {
      _filter = _TransactionFilter.moneyIn;
    }
  }

  // ===========================================================================
  // LOAD
  // ===========================================================================

  Future<
      ({
        WalletSummaryModel summary,
        List<WalletTransactionModel> items,
      })> _load() async {
    final results = await Future.wait<Object>([
      _repository.getSummary(),
      _repository.getTransactions(),
    ]);

    final items =
        results[1] as List<WalletTransactionModel>;

    items.sort(
      (a, b) => b.createdAt.compareTo(
        a.createdAt,
      ),
    );

    return (
      summary: results[0] as WalletSummaryModel,
      items: items,
    );
  }

  Future<void> _refresh() async {
    setState(() {
      _wallet = _load();
      if (!widget.isDoctor) _topUps = ManualTopUpRepository().getMyTopUps().catchError((Object _) => <ManualTopUpRequest>[]);
    });

    await _wallet;
  }

  Future<void> _openAddMoney() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const ManualTransferPaymentScreen(),
      ),
    );
    if (added == true && mounted) await _refresh();
  }

  Future<void> _openWithdrawal(WalletSummaryModel summary) async {
    final requested = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => DoctorWithdrawalScreen(
          availableBalance: summary.balance,
        ),
      ),
    );
    if (requested == true && mounted) await _refresh();
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================
  
  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _buildWallet)),
  );

  Widget _buildWallet(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            top: !widget.embedded,
            bottom: false,
            child: widget.isDoctor && !widget.embedded
                ? V2AccountBar(
                    title: strings['wallet'],
                    backLabel: strings['back'],
                    onBack: () => Navigator.pop(context),
                  )
                : _WalletHeading(strings['wallet']),
          ),
          Expanded(
            child: FutureBuilder(
              future: _wallet,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(color: V2Colors.detail),
                  );
                }
                if (snapshot.hasError) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(V2Metrics.edge),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 16,
                        children: [
                          Text(
                            _readableError(snapshot.error!),
                            style: v2Type(15, 21, color: V2Colors.detail),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(
                            width: 174,
                            child: V2PrimaryButton(
                              label: strings['retry'],
                              onPressed: _refresh,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final data = snapshot.data!;
                final visibleItems = _filteredItems(data.items);
                return RefreshIndicator(
                  color: V2Colors.detail,
                  onRefresh: _refresh,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                        sliver: SliverToBoxAdapter(
                          child: _WalletBalanceCard(
                            summary: data.summary,
                            isDoctor: widget.isDoctor,
                            onAction: widget.isDoctor
                                ? () => _openWithdrawal(data.summary)
                                : _openAddMoney,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                        sliver: SliverToBoxAdapter(
                          child: Wrap(
                            spacing: 8,
                            children: [
                              for (final (value, label) in [
                                (_TransactionFilter.moneyIn, 'walletMoneyIn'),
                                (_TransactionFilter.moneyOut, 'walletMoneyOut'),
                              ])
                                V2FilterChip(
                                  label: strings[label],
                                  minimumWidth: 92,
                                  selected: _filter == value,
                                  neutralSelection: true,
                                  onPressed: () => setState(() => _filter = value),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (!widget.isDoctor && _filter == _TransactionFilter.moneyIn)
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: V2Metrics.edge),
                          sliver: SliverToBoxAdapter(
                            child: _PatientTopUpHistory(requests: _topUps),
                          ),
                        ),
                      if (visibleItems.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(V2Metrics.edge),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 10,
                                children: [
                                  const _WalletIcon('consult_fee'),
                                  Text(
                                    strings[_filter == _TransactionFilter.moneyIn
                                        ? 'walletNoMoneyIn' : 'walletNoMoneyOut'],
                                    textAlign: TextAlign.center,
                                    style: v2Type(17, 23, weight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else ..._buildTransactionGroups(visibleItems),
                      const SliverToBoxAdapter(child: SizedBox(height: 20)),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // FILTER
  // ===========================================================================
List<WalletTransactionModel> _filteredItems(
  List<WalletTransactionModel> items,
) {
  switch (_filter) {
    case _TransactionFilter.moneyIn:
      return items
          .where((item) => item.isCredit)
          .toList();

    case _TransactionFilter.moneyOut:
      return items
          .where((item) => item.isDebit)
          .toList();
  }
}

  // ===========================================================================
  // PERIOD
  // ===========================================================================

  bool _isInsideSelectedPeriod(
    WalletTransactionModel item,
  ) {
    final date = item.createdAt.toLocal();

    final selected = DateTime(
      _earningsDate.year,
      _earningsDate.month,
      _earningsDate.day,
    );

    final start = switch (_earningsPeriod) {
      _EarningsPeriod.day => selected,

      _EarningsPeriod.week => selected.subtract(
          Duration(
            days: selected.weekday - DateTime.monday,
          ),
        ),

      _EarningsPeriod.month => DateTime(
          selected.year,
          selected.month,
        ),
    };

    final end = switch (_earningsPeriod) {
      _EarningsPeriod.day => start.add(
          const Duration(days: 1),
        ),

      _EarningsPeriod.week => start.add(
          const Duration(days: 7),
        ),

      _EarningsPeriod.month => DateTime(
          selected.year,
          selected.month + 1,
        ),
    };

    return !date.isBefore(start) &&
        date.isBefore(end);
  }

  Future<void> _pickEarningsDate() async {
    final picked = await showV2DatePicker(
      context: context,
      initialDate: _earningsDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),

      purpose: switch (_earningsPeriod) {
        _EarningsPeriod.day => V2CalendarPurpose.date,
        _EarningsPeriod.week => V2CalendarPurpose.week,
        _EarningsPeriod.month => V2CalendarPurpose.month,
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _earningsDate = picked;
      });
    }
  }

  // ===========================================================================
  // TRANSACTION GROUPS
  // ===========================================================================

  List<Widget> _buildTransactionGroups(
    List<WalletTransactionModel> items,
  ) {
    final groups =
        <DateTime, List<WalletTransactionModel>>{};

    for (final item in items) {
      final local = item.createdAt.toLocal();

      final day = DateTime(
        local.year,
        local.month,
        local.day,
      );

      groups.putIfAbsent(
        day,
        () => [],
      );

      groups[day]!.add(item);
    }

    final entries = groups.entries.toList()
      ..sort(
        (a, b) => b.key.compareTo(
          a.key,
        ),
      );

    return entries.map(
      (entry) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: V2Metrics.edge),
            child: _WalletTransactionGroup(
              date: entry.key,
              items: entry.value,
              isDoctor: widget.isDoctor,
            ),
          ),
        );
      },
    ).toList();
  }

  String _readableError(
    Object error,
  ) {
    return AppErrorMessage.from(error);
  }
}

class _WalletPeriodFilter extends StatelessWidget {
  const _WalletPeriodFilter({
    required this.isDoctor,
    required this.selected,
    required this.selectedDate,
    required this.amount,
    required this.onChanged,
    required this.onDateTap,
  });

  final bool isDoctor;

  final _EarningsPeriod selected;

  final DateTime selectedDate;

  final double amount;

  final ValueChanged<_EarningsPeriod>
      onChanged;

  final VoidCallback onDateTap;

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat(
      '#,##0.00',
    );

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(
        16,
        0,
        16,
        18,
      ),
      child: Container(
        padding: const EdgeInsets.all(
          15,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(
            16,
          ),
        ),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            // Doctor keeps selected earnings.
            //
            // Patient does NOT show:
            // "Spent on selected day/week/month"

            if (isDoctor) ...[
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          _doctorPeriodLabel,
                          style:
                              GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: AppColors
                                .textSecondary,
                          ),
                        ),

                        const SizedBox(
                          height: 4,
                        ),

                        Text(
                          'Rs. ${money.format(amount)}',
                          style:
                              GoogleFonts.outfit(
                            fontSize: 22,
                            fontWeight:
                                FontWeight.w500,
                            letterSpacing: -0.4,
                            color: AppColors
                                .textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(
                        0xFFEDF8F1,
                      ),
                      borderRadius:
                          BorderRadius.circular(
                        11,
                      ),
                    ),
                    child: const Icon(
                      Icons.trending_up_rounded,
                      size: 20,
                      color: Color(
                        0xFF16834A,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 14,
              ),
            ],

            // -----------------------------------------------------------------
            // DAY / WEEK / MONTH
            // -----------------------------------------------------------------

            Row(
              children:
                  _EarningsPeriod.values.map(
                (period) {
                  final active =
                      period == selected;

                  return Expanded(
                    child: Padding(
                      padding:
                          EdgeInsets.only(
                        right: period ==
                                _EarningsPeriod
                                    .month
                            ? 0
                            : 7,
                      ),
                      child: Material(
                        color: active
                            ? AppColors.brand
                            : Colors.white,
                        borderRadius:
                            BorderRadius.circular(
                          10,
                        ),
                        child: InkWell(
                          onTap: () {
                            onChanged(period);
                          },
                          borderRadius:
                              BorderRadius.circular(
                            10,
                          ),
                          child: Padding(
                            padding:
                                const EdgeInsets
                                    .symmetric(
                              vertical: 9,
                            ),
                            child: Text(
                              switch (period) {
                                _EarningsPeriod.day =>
                                  'Day',
                                _EarningsPeriod.week =>
                                  'Week',
                                _EarningsPeriod.month =>
                                  'Month',
                              },
                              textAlign:
                                  TextAlign.center,
                              style:
                                  GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight:
                                    FontWeight.w500,
                                color: active
                                    ? Colors.white
                                    : AppColors
                                        .textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ).toList(),
            ),

            const SizedBox(
              height: 10,
            ),

            // -----------------------------------------------------------------
            // DATE
            // -----------------------------------------------------------------

            Material(
              color: Colors.white,
              borderRadius:
                  BorderRadius.circular(
                10,
              ),
              child: InkWell(
                onTap: onDateTap,
                borderRadius:
                    BorderRadius.circular(
                  10,
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 17,
                        color: AppColors
                            .textSecondary,
                      ),

                      const SizedBox(
                        width: 8,
                      ),

                      Expanded(
                        child: Text(
                          _dateLabel,
                          style:
                              GoogleFonts.outfit(
                            fontSize: 11.8,
                            fontWeight:
                                FontWeight.w500,
                            color: Colors.black,
                          ),
                        ),
                      ),

                      const Icon(
                        Icons.expand_more_rounded,
                        size: 19,
                        color: Colors.black,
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
  }

  String get _doctorPeriodLabel {
    return switch (selected) {
      _EarningsPeriod.day =>
        'Selected day earnings',

      _EarningsPeriod.week =>
        'Selected week earnings',

      _EarningsPeriod.month =>
        'Selected month earnings',
    };
  }

  String get _dateLabel {
    final date = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );

    return switch (selected) {
      _EarningsPeriod.day =>
        DateFormat(
          'dd MMM yyyy',
        ).format(date),

      _EarningsPeriod.week => () {
          final start = date.subtract(
            Duration(
              days:
                  date.weekday - DateTime.monday,
            ),
          );

          final end = start.add(
            const Duration(
              days: 6,
            ),
          );

          return '${DateFormat('dd MMM').format(start)} - '
              '${DateFormat('dd MMM yyyy').format(end)}';
        }(),

      _EarningsPeriod.month =>
        DateFormat(
          'MMMM yyyy',
        ).format(date),
    };
  }
}

// =============================================================================
// MONEY IN / MONEY OUT FILTER
// =============================================================================

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.transaction, required this.isDoctor});

  final WalletTransactionModel transaction;
  final bool isDoctor;

  @override
  Widget build(BuildContext context) => _WalletTransactionTile(
    transaction: transaction,
    description: _activityDescription(context),
    isDoctor: isDoctor,
    onTap: () => _showDetails(context),
  );

  String get _fallbackDescription {
    return switch (transaction.type) {
      WalletTransactionType.walletTopUp =>
        'Funds added to your wallet',

      WalletTransactionType.walletTopUpReversal =>
        'JazzCash payment reversed',

      WalletTransactionType.walletRecovery =>
        'Reversed payment amount recovered',

      WalletTransactionType.consultationPayment =>
        'Paid for a consultation',

      WalletTransactionType.doctorEarning =>
        'Earnings from a consultation',

      WalletTransactionType.platformCommission =>
        'Service fee for consultation',

      WalletTransactionType.consultationRefund =>
        'Consultation payment returned',

      WalletTransactionType.doctorRefundDebit =>
        'Consultation earning refunded',

      WalletTransactionType.doctorWithdrawal =>
        'Funds withdrawn to your account',

      WalletTransactionType.platformCommissionRefund =>
        'Service fee reversed',

      WalletTransactionType.unknown =>
        'Wallet activity',
    };
  }

  String _activityDescription(BuildContext context) {
    if (transaction.type ==
        WalletTransactionType.doctorEarning) {
      final commission =
          (transaction.metadata['commission']
                  as num?)
              ?.toDouble();

      final gross =
          (transaction.metadata['gross_fee']
                  as num?)
              ?.toDouble();

      final rate = (transaction.metadata[
                      'commission_rate']
                  as num?)
              ?.toDouble() ??
          (gross != null &&
                  gross > 0 &&
                  commission != null
              ? commission / gross
              : 0.25);

      if (commission != null) {
        if (usesPersian(context)) {
          final percent = localizeAmountInput(
            (rate * 100).toStringAsFixed(0),
            persian: true,
          );
          return '${V2Strings.of(context)['walletCommission']} · $percent٪ '
              '${formatPkr(context, commission, decimals: 2)}';
        }
        return '${(rate * 100).toStringAsFixed(0)}% commission: '
            'Rs. ${NumberFormat('#,##0.00').format(commission)}';
      }
    }

    final saved =
        transaction.description.trim();

    return saved.isNotEmpty
        ? saved
        : _fallbackDescription;
  }

  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      isScrollControlled: true,
      barrierColor: V2AuthSheet.scrim,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: _WalletTransactionReceipt(
            transaction: transaction,
            isDoctor: isDoctor,
          ),
        ),
      ),
    );
  }
}

String _walletShortReference(String value) {
  final clean = value.trim();
  if (clean.length <= 14) return clean;
  return '${clean.substring(0, 8)}…${clean.substring(clean.length - 4)}';
}

String _transactionTitle(
  BuildContext context,
  WalletTransactionType type, {
  required bool isDoctor,
}) {
  if (isDoctor && usesPersian(context)) {
    final strings = V2Strings.of(context);
    return strings[switch (type) {
      WalletTransactionType.walletTopUp => 'walletTxTopUp',
      WalletTransactionType.walletTopUpReversal => 'walletTxReversal',
      WalletTransactionType.walletRecovery => 'walletTxRecovery',
      WalletTransactionType.consultationPayment => 'walletTxConsultPayment',
      WalletTransactionType.doctorEarning => 'walletTxConsultEarning',
      WalletTransactionType.platformCommission => 'walletCommission',
      WalletTransactionType.consultationRefund => 'walletTxConsultRefund',
      WalletTransactionType.doctorRefundDebit => 'walletTxRefundDebit',
      WalletTransactionType.doctorWithdrawal => 'walletTxWithdrawn',
      WalletTransactionType.platformCommissionRefund => 'walletTxCommissionRefund',
      WalletTransactionType.unknown => 'walletTxActivity',
    }];
  }
  return switch (type) {
    WalletTransactionType.walletTopUp =>
      'Wallet top-up',

    WalletTransactionType.walletTopUpReversal =>
      'Payment reversed',

    WalletTransactionType.walletRecovery =>
      'Balance recovery',

    WalletTransactionType.consultationPayment =>
      'Consultation payment',

    WalletTransactionType.doctorEarning =>
      'Consultation earning',

    WalletTransactionType.platformCommission =>
      'Platform commission',

    WalletTransactionType.consultationRefund =>
      'Consultation refund',

    WalletTransactionType.doctorRefundDebit =>
      'Refund deduction',

    WalletTransactionType.doctorWithdrawal =>
      'Funds withdrawn',

    WalletTransactionType.platformCommissionRefund =>
      'Commission refund',

    WalletTransactionType.unknown =>
      'Wallet activity',
  };
}

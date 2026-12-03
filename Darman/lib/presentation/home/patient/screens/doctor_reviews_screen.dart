import 'package:darmaan/core/models/consultation_review_model.dart';
import 'package:darmaan/core/models/doctor_review_summary_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:intl/intl.dart' show DateFormat;

class DoctorReviewsScreen extends StatefulWidget {
  const DoctorReviewsScreen({super.key, required this.doctor, this.repository});
  final PatientRepository? repository;
  final UserModel doctor;

  @override
  State<DoctorReviewsScreen> createState() => _DoctorReviewsScreenState();
}

class _DoctorReviewsScreenState extends State<DoctorReviewsScreen> {
  static const _pageSize = 20;
  late final _repository = widget.repository ?? PatientRepository();
  final _scrollController = ScrollController();
  final List<ConsultationReviewModel> _reviews = [];
  DoctorReviewSummaryModel? _summary;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _pageFailed = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadInitial();
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 300 &&
        !_loading &&
        !_loadingMore &&
        !_pageFailed &&
        _hasMore) {
      _loadMore();
    }
  }

  Future<void> _loadInitial() async {
    if (_loadingMore) return;
    setState(() {
      _loading = true;
      _failed = false;
      _pageFailed = false;
    });
    try {
      final results = await Future.wait([
        _repository.getDoctorReviewSummary(widget.doctor.uid),
        _repository.getDoctorReviews(widget.doctor.uid, limit: _pageSize),
      ]);
      if (!mounted) return;
      final items = results[1] as List<ConsultationReviewModel>;
      setState(() {
        _summary = results[0] as DoctorReviewSummaryModel;
        _reviews
          ..clear()
          ..addAll(items);
        _hasMore = items.length == _pageSize;
      });
    } catch (error) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    setState(() {
      _loadingMore = true;
      _pageFailed = false;
    });
    try {
      final items = await _repository.getDoctorReviews(
        widget.doctor.uid,
        limit: _pageSize,
        offset: _reviews.length,
      );
      if (!mounted) return;
      setState(() {
        _reviews.addAll(
          items.where((item) => !_reviews.any((old) => old.id == item.id)),
        );
        _hasMore = items.length == _pageSize;
      });
    } catch (_) {
      if (mounted) setState(() => _pageFailed = true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _screen)),
  );

  Widget _screen(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            V2AccountBar(
              title: strings['patientReviews'],
              backLabel: strings['back'],
              onBack: () => Navigator.maybePop(context),
              titleStyle: v2Type(
                19,
                25,
                weight: FontWeight.w500,
                tracking: -2.8,
                percent: true,
              ),
              separatorColor: _reviewDivider,
              separatorGap: 4,
            ),
            Expanded(
              child: _loading
                  ? const AppListShimmer(itemCount: 4, horizontalPadding: 24)
                  : _failed
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              strings['reviewsError'],
                              style: v2Type(15, 21),
                            ),
                            const SizedBox(height: 16),
                            V2PrimaryButton(
                              label: strings['retry'],
                              onPressed: _loadInitial,
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadInitial,
                      child: CustomScrollView(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 23, 24, 25),
                            sliver: SliverToBoxAdapter(
                              child: _SummaryCard(summary: _summary!),
                            ),
                          ),
                          if (_reviews.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  spacing: 5,
                                  children: [
                                    Text(
                                      strings['noReviews'],
                                      style: v2Type(
                                        16,
                                        21,
                                        weight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      strings['noReviewsDetail'],
                                      textAlign: TextAlign.center,
                                      style: _reviewDetail(13, 17),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              sliver: SliverList.separated(
                                itemCount: _reviews.length,
                                itemBuilder: (_, index) =>
                                    V2PatientReview(review: _reviews[index]),
                                separatorBuilder: (_, _) => Padding(
                                  padding: const EdgeInsets.only(
                                    top: 22,
                                    bottom: 20,
                                  ),
                                  child: Divider(
                                    height: 1,
                                    color: _reviewDivider,
                                  ),
                                ),
                              ),
                            ),
                          if (_loadingMore || _pageFailed)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: _pageFailed
                                    ? V2PrimaryButton(
                                        label: strings['retry'],
                                        onPressed: _loadMore,
                                      )
                                    : const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                              ),
                            ),
                          const SliverToBoxAdapter(child: SizedBox(height: 24)),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

Color get _reviewDivider => V2Colors.ink.withValues(alpha: .075);
TextStyle _reviewDetail(double size, double height) => v2Type(
  size,
  height,
  tracking: -.8,
  percent: true,
  color: V2Colors.ink.withValues(alpha: .72),
);

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});
  final DoctorReviewSummaryModel summary;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final count = summary.reviewCount;
    final countLabel =
        strings[count == 1 ? 'reviewCountOne' : 'reviewCountMany'].replaceAll(
          '{count}',
          '$count',
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 24, 18),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 5),
                    Text(
                      summary.averageRating.toStringAsFixed(1),
                      textDirection: TextDirection.ltr,
                      style: v2Type(
                        41,
                        48,
                        weight: FontWeight.w500,
                        tracking: -4,
                        percent: true,
                      ),
                    ),
                    const SizedBox(height: 7),
                    _ReviewStars(
                      rating: summary.averageRating,
                      size: 15,
                      gap: 3,
                    ),
                    const SizedBox(height: 16),
                    Text(countLabel, style: _reviewDetail(13, 17)),
                  ],
                ),
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: V2Colors.ink.withValues(alpha: .12),
              ),
              const SizedBox(width: 17),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  spacing: 8,
                  children: [
                    for (var stars = 5; stars >= 1; stars--)
                      Row(
                        spacing: 8,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 7),
                            child: Text(
                              '$stars',
                              textDirection: TextDirection.ltr,
                              style: v2Type(
                                12,
                                16,
                                weight: FontWeight.w500,
                                tracking: -2.8,
                                percent: true,
                              ),
                            ),
                          ),
                          _ReviewStar(
                            size: 12,
                            lit: (summary.starCounts[stars] ?? 0) > 0,
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2.5),
                              child: LinearProgressIndicator(
                                value: summary
                                    .fractionFor(stars)
                                    .clamp(0, 1)
                                    .toDouble(),
                                minHeight: 5,
                                backgroundColor: V2Colors.ink.withValues(
                                  alpha: .12,
                                ),
                                color: V2Colors.brand,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 4),
                            child: Text(
                              '${summary.starCounts[stars] ?? 0}',
                              textDirection: TextDirection.ltr,
                              style: _reviewDetail(12, 16),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewStar extends StatelessWidget {
  const _ReviewStar({required this.size, required this.lit, this.half = false});
  final double size;
  final bool lit;
  final bool half;

  @override
  Widget build(BuildContext context) => V2Artwork(
    half ? 'review_half_star' : 'review_star',
    width: size,
    tint: lit ? null : V2Colors.ink.withValues(alpha: .24),
  );
}

class _ReviewStars extends StatelessWidget {
  const _ReviewStars({
    required this.rating,
    required this.size,
    required this.gap,
  });
  final double rating;
  final double size;
  final double gap;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      spacing: gap,
      children: [
        for (var index = 0; index < 5; index++)
          _ReviewStar(
            size: size,
            lit: rating - index >= .5,
            half: rating - index >= .5 && rating - index < 1,
          ),
      ],
    ),
  );
}

class V2PatientReview extends StatelessWidget {
  const V2PatientReview({super.key, required this.review});
  final ConsultationReviewModel review;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final name = review.patientName.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            V2Avatar(
              diameter: 42,
              background: V2Colors.paleBlue,
              fallback: Text(
                name.isEmpty ? '' : name.characters.first.toUpperCase(),
                style: v2Type(
                  16,
                  22,
                  weight: FontWeight.w500,
                  tracking: -2.8,
                  percent: true,
                  color: const Color(0xff0061c4),
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: v2Type(
                      16,
                      21,
                      weight: FontWeight.w500,
                      tracking: -2.8,
                      percent: true,
                    ),
                  ),
                  Row(
                    spacing: 5,
                    children: [
                      const V2Artwork('review_verified', width: 13),
                      Flexible(
                        child: Text(
                          strings['verifiedConsultation'],
                          style: _reviewDetail(12, 17),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                DateFormat(
                  'd MMM yyyy',
                  locale,
                ).format(review.createdAt.toLocal()),
                textAlign: TextAlign.end,
                style: _reviewDetail(11, 16),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Semantics(
          label: '${review.rating}/5',
          child: _ReviewStars(
            rating: review.rating.toDouble(),
            size: 17,
            gap: 4,
          ),
        ),
        const SizedBox(height: 13),
        Text(
          review.review ?? strings['ratingOnly'],
          style: v2Type(15, 21, tracking: -.8, percent: true),
        ),
      ],
    );
  }
}

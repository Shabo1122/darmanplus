import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/patient/repository/medicines_interest_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({
    super.key,
    required this.patientId,
    required this.onLogin,
    this.active = true,
  });

  final String? patientId;
  final VoidCallback onLogin;
  final bool active;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  bool _registered = false;
  int _request = 0;

  StoreInterestRepository _repository(String id) =>
      StoreInterestRepository(Supabase.instance.client, id);

  @override
  void initState() {
    super.initState();
    if (widget.active) _refresh();
  }

  @override
  void didUpdateWidget(StoreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.patientId != oldWidget.patientId) {
      _request++;
      _registered = false;
    }
    if (widget.active &&
        (!oldWidget.active || widget.patientId != oldWidget.patientId)) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final id = widget.patientId;
    if (id == null) return;
    final request = ++_request;
    try {
      final interest = await _repository(id).load();
      if (mounted && request == _request) {
        setState(() => _registered = interest?.active ?? false);
      }
    } catch (_) {
      // The sheet offers an explicit reload if its own read also fails.
    }
  }

  Future<void> _openInterest() async {
    final id = widget.patientId;
    if (id == null) {
      widget.onLogin();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: _StoreInterestSheet(
            repository: _repository(id),
            onStatusChanged: (registered) {
              if (!mounted || widget.patientId != id) return;
              _request++;
              setState(() => _registered = registered);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return ColoredBox(
      color: V2Colors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _StoreHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 22),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 496),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _StoreCategoryGrid(),
                        const SizedBox(height: 20),
                        Text(
                          strings['storeComingSoon'],
                          textAlign: TextAlign.center,
                          style: v2Type(19, 25, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            strings[_registered
                                ? 'medicinesInterestSaved'
                                : 'medicinesInterestPrompt'],
                            textAlign: TextAlign.center,
                            style: v2Type(14, 19, color: V2Colors.secondaryInk),
                          ),
                        ),
                        const SizedBox(height: 14),
                        V2PrimaryButton(
                          label:
                              strings[_registered
                                  ? 'medicinesInterestEdit'
                                  : 'medicinesInterestAction'],
                          onPressed: _openInterest,
                          fill: _registered ? V2Colors.field : V2Colors.brand,
                          foreground: _registered
                              ? V2Colors.ink
                              : V2Colors.surface,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreHeader extends StatelessWidget {
  const _StoreHeader();

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return ColoredBox(
      color: V2Colors.surface,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 528),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 17, 16, 19),
            child: Row(
              children: [
                const V2Artwork('store_mark', width: 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 7,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            strings['store'],
                            style: v2Type(
                              16,
                              21,
                              weight: FontWeight.w500,
                              tracking: -.35,
                              color: V2Colors.strongInk,
                            ),
                          ),
                          const V2Artwork('verified', width: 14),
                        ],
                      ),
                      Text(
                        strings['delivery'],
                        style: v2Type(13, 17, color: V2Colors.detail),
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
  }
}

class _StoreCategoryGrid extends StatelessWidget {
  const _StoreCategoryGrid();

  static const _columnGap = 18.0;
  static const _rowGap = 16.0;
  static const _compactGap = 10.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columnWidth = (constraints.maxWidth - _columnGap) / 2;
      final landscapeHeight = columnWidth * .38;
      final compactHeight = (columnWidth - _compactGap) / 2 * .86;

      return Column(
        spacing: _rowGap,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _columnGap,
            children: [
              Expanded(
                child: _StoreTile(
                  category: StoreCategory.skincare,
                  height: landscapeHeight,
                  artworkOverhang: 16,
                ),
              ),
              Expanded(
                child: _StoreTile(
                  category: StoreCategory.makeup,
                  height: landscapeHeight,
                  artworkOverhang: 16,
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _columnGap,
            children: [
              Expanded(
                child: Column(
                  spacing: _rowGap,
                  children: [
                    _StoreTile(
                      category: StoreCategory.haircare,
                      height: landscapeHeight,
                      artworkOverhang: 16,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: _compactGap,
                      children: [
                        Expanded(
                          child: _StoreTile(
                            category: StoreCategory.personalCare,
                            height: compactHeight,
                            compact: true,
                          ),
                        ),
                        Expanded(
                          child: _StoreTile(
                            category: StoreCategory.motherAndBaby,
                            height: compactHeight,
                            compact: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _StoreTile(
                  category: StoreCategory.medicines,
                  height: landscapeHeight + compactHeight + _rowGap + 28,
                  artworkOverhang: 8,
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _StoreTile extends StatelessWidget {
  const _StoreTile({
    required this.category,
    required this.height,
    this.artworkOverhang = 0,
    this.compact = false,
  });

  final StoreCategory category;
  final double height;
  final double artworkOverhang;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final artHeight = height + artworkOverhang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: artHeight,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned.fill(
                top: artworkOverhang,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: V2Colors.field,
                    borderRadius: BorderRadius.circular(compact ? 17 : 22),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(6, 0, 6, compact ? 3 : 1),
                child: Image.asset(
                  'assets/v2/store/${category.code}.webp',
                  height: artHeight,
                  cacheHeight:
                      (artHeight * MediaQuery.devicePixelRatioOf(context))
                          .ceil(),
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          V2Strings.of(context)[category.labelKey],
          textAlign: TextAlign.center,
          style: v2Type(
            compact ? 12 : 14,
            compact ? 15 : 18,
            weight: FontWeight.w500,
            color: V2Colors.secondaryInk,
          ),
        ),
      ],
    );
  }
}

class _StoreInterestSheet extends StatefulWidget {
  const _StoreInterestSheet({
    required this.repository,
    required this.onStatusChanged,
  });

  final StoreInterestRepository repository;
  final ValueChanged<bool> onStatusChanged;

  @override
  State<_StoreInterestSheet> createState() => _StoreInterestSheetState();
}

class _StoreInterestSheetState extends State<_StoreInterestSheet> {
  final _city = TextEditingController();
  final _categories = <StoreCategory>{};
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _saveFailed = false;
  bool _registered = false;
  bool _withdrawFailed = false;
  StoreInterest? _confirmation;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final interest = await widget.repository.load();
      if (!mounted) return;
      if (interest != null) {
        _city.text = interest.city;
        _registered = interest.active;
        _categories.addAll(interest.categories);
      }
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _save() async {
    if (_saving || _categories.isEmpty || _city.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveFailed = false;
      _withdrawFailed = false;
    });
    final onStatusChanged = widget.onStatusChanged;
    final interest = StoreInterest(
      city: _city.text.trim(),
      categories: Set.of(_categories),
    );
    try {
      await widget.repository.save(interest);
      onStatusChanged(true);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        _saving = false;
        _confirmation = interest;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  Future<void> _withdraw() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveFailed = false;
      _withdrawFailed = false;
    });
    final onStatusChanged = widget.onStatusChanged;
    try {
      await widget.repository.withdraw();
      onStatusChanged(false);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _withdrawFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: V2SheetSurface(
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: AnimatedSize(
              alignment: Alignment.topCenter,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: V2Colors.sheetSeparator,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  if (_confirmation case final interest?)
                    _StoreInterestConfirmation(interest: interest)
                  else ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            strings['medicinesInterestTitle'],
                            style: v2Type(22, 28, weight: FontWeight.w500),
                          ),
                        ),
                        V2IconAction(
                          label: MaterialLocalizations.of(
                            context,
                          ).closeButtonTooltip,
                          fill: V2Colors.field,
                          visualSize: 34,
                          art: const V2Artwork('auth_close', width: 14),
                          onPressed: _saving
                              ? null
                              : () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_loadFailed) ...[
                      const SizedBox(height: 8),
                      Text(
                        strings['medicinesInterestLoadError'],
                        style: v2Type(14, 20),
                      ),
                      const SizedBox(height: 14),
                      V2PrimaryButton(
                        label: strings['retry'],
                        onPressed: () {
                          setState(() {
                            _loading = true;
                            _loadFailed = false;
                          });
                          _load();
                        },
                      ),
                    ] else ...[
                      Text(
                        strings['storeInterestSupport'],
                        style: v2Type(14, 19, color: V2Colors.detail),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 2,
                        children: [
                          for (final need in StoreCategory.values)
                            FilterChip(
                              label: Text(strings[need.labelKey]),
                              labelStyle: v2Type(14, 19),
                              selected: _categories.contains(need),
                              side: BorderSide.none,
                              shape: const StadiumBorder(),
                              backgroundColor: V2Colors.field,
                              selectedColor: V2Colors.paleBlue,
                              onSelected: _saving
                                  ? null
                                  : (selected) => setState(() {
                                      if (selected) {
                                        _categories.add(need);
                                      } else {
                                        _categories.remove(need);
                                      }
                                    }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _city,
                        enabled: !_saving,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        maxLength: 80,
                        style: v2Type(15, 21),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: strings['medicinesInterestCity'],
                          labelStyle: v2Type(14, 19, color: V2Colors.detail),
                          filled: true,
                          fillColor: V2Colors.field,
                          counterText: '',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              V2Metrics.fieldRadius,
                            ),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        strings['medicinesInterestDisclosure'],
                        style: v2Type(12.5, 18, color: V2Colors.detail),
                      ),
                      if (_saveFailed || _withdrawFailed)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              strings[_withdrawFailed
                                  ? 'storeInterestWithdrawError'
                                  : 'medicinesInterestSaveError'],
                              style: v2Type(
                                13,
                                18,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                      V2PrimaryButton(
                        label:
                            strings[_saving
                                ? 'medicinesInterestSaving'
                                : _registered
                                ? 'storeInterestUpdate'
                                : 'medicinesInterestSubmit'],
                        onPressed:
                            _saving ||
                                _categories.isEmpty ||
                                _city.text.trim().isEmpty
                            ? null
                            : _save,
                      ),
                      if (_registered)
                        TextButton(
                          onPressed: _saving ? null : _withdraw,
                          style: TextButton.styleFrom(
                            foregroundColor: V2Colors.detail,
                          ),
                          child: Text(strings['storeInterestWithdraw']),
                        ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StoreInterestConfirmation extends StatelessWidget {
  const _StoreInterestConfirmation({required this.interest});

  final StoreInterest interest;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return Column(
      children: [
        const SizedBox(height: 20),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .72, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 380),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: V2Colors.paleBlue,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: 56,
              child: Icon(Icons.check_rounded, size: 29, color: V2Colors.brand),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(
            strings['storeInterestConfirmed'],
            textAlign: TextAlign.center,
            style: v2Type(23, 29, weight: FontWeight.w500, tracking: -.5),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          strings['storeInterestSavedDetail'],
          textAlign: TextAlign.center,
          style: v2Type(14, 20, color: V2Colors.secondaryInk),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: V2Colors.neutral,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: V2Colors.secondaryInk,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      interest.city,
                      style: v2Type(15, 20, weight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final category in StoreCategory.values)
                    if (interest.categories.contains(category))
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: V2Colors.surface,
                          borderRadius: BorderRadius.circular(V2Metrics.pill),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Text(
                            strings[category.labelKey],
                            style: v2Type(13, 17, color: V2Colors.secondaryInk),
                          ),
                        ),
                      ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        V2PrimaryButton(
          label: strings['done'],
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

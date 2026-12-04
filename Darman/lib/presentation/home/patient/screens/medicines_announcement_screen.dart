import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/patient/repository/medicines_interest_repository.dart';
import 'package:flutter/material.dart';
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
    final registered = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: _StoreInterestSheet(repository: _repository(id)),
        ),
      ),
    );
    if (mounted && registered != null && widget.patientId == id) {
      _request++;
      setState(() => _registered = registered);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 18, 26),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 496),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings['store'],
                        style: v2Type(
                          26,
                          32,
                          weight: FontWeight.w500,
                          tracking: -3,
                          percent: true,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings['storeTagline'],
                        style: v2Type(14, 19, color: V2Colors.secondaryInk),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const _StoreCategoryGrid(),
                const SizedBox(height: 22),
                Semantics(
                  liveRegion: true,
                  child: Column(
                    children: [
                      Text(
                        strings[_registered
                            ? 'medicinesInterestSaved'
                            : 'storeComingSoon'],
                        textAlign: TextAlign.center,
                        style: v2Type(
                          19,
                          25,
                          weight: FontWeight.w500,
                          tracking: -2,
                          percent: true,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings[_registered
                            ? 'storeInterestSavedDetail'
                            : 'medicinesInterestPrompt'],
                        textAlign: TextAlign.center,
                        style: v2Type(14, 19, color: V2Colors.detail),
                      ),
                    ],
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
                  foreground: _registered ? V2Colors.ink : V2Colors.surface,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StoreCategoryGrid extends StatelessWidget {
  const _StoreCategoryGrid();
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final tileWidth = (constraints.maxWidth - 2 * _gap) / 3;
      final artHeight = (tileWidth * .86).clamp(68.0, 117.0).toDouble();

      Widget compact(StoreCategory category) => _StoreTile(
        category: category,
        artHeight: artHeight,
        artWidth: tileWidth * (category == StoreCategory.makeup ? .91 : .86),
      );

      Widget row(List<Widget> tiles) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _gap,
          children: tiles,
        ),
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          row([
            for (final category in [
              StoreCategory.skincare,
              StoreCategory.makeup,
              StoreCategory.haircare,
            ])
              Expanded(child: compact(category)),
          ]),
          row([
            Expanded(
              child: _StoreTile(
                category: StoreCategory.medicines,
                wide: true,
                artHeight: artHeight + 27,
                artWidth: tileWidth * 1.18,
              ),
            ),
            SizedBox(
              width: tileWidth,
              child: compact(StoreCategory.personalCare),
            ),
          ]),
          _StoreTile(
            category: StoreCategory.motherAndBaby,
            wide: true,
            artHeight: artHeight * .93,
            artWidth: tileWidth * 1.44,
          ),
        ],
      );
    },
  );
}

class _StoreTile extends StatelessWidget {
  const _StoreTile({
    required this.category,
    required this.artHeight,
    required this.artWidth,
    this.wide = false,
  });

  final StoreCategory category;
  final double artHeight;
  final double artWidth;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final mother = category == StoreCategory.motherAndBaby;
    final label = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        12,
        wide ? 11 : 9,
        wide ? 0 : 8,
        4,
      ),
      child: Text(
        V2Strings.of(context)[category.labelKey],
        style: v2Type(
          wide ? 15 : 13.5,
          wide ? 20 : 17,
          weight: FontWeight.w500,
          color: V2Colors.strongInk,
        ),
      ),
    );
    final art = Padding(
      padding: const EdgeInsetsDirectional.only(end: 5, bottom: 5),
      child: SizedBox(
        height: artHeight,
        width: artWidth,
        child: Image.asset(
          'assets/v2/store/${category.code}.webp',
          cacheHeight: (artHeight * MediaQuery.devicePixelRatioOf(context))
              .ceil(),
          fit: BoxFit.contain,
          alignment: AlignmentDirectional.bottomEnd,
          excludeFromSemantics: true,
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
      child: ColoredBox(
        color: V2Colors.neutral,
        child: wide
            ? Row(
                crossAxisAlignment: mother
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  Expanded(child: label),
                  Align(alignment: AlignmentDirectional.bottomEnd, child: art),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label,
                  const Spacer(),
                  Align(alignment: AlignmentDirectional.bottomEnd, child: art),
                ],
              ),
      ),
    );
  }
}

class _StoreInterestSheet extends StatefulWidget {
  const _StoreInterestSheet({required this.repository});

  final StoreInterestRepository repository;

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
    try {
      await widget.repository.save(
        StoreInterest(city: _city.text, categories: _categories),
      );
      if (mounted) Navigator.of(context).pop(true);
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
    try {
      await widget.repository.withdraw();
      if (mounted) Navigator.of(context).pop(false);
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
            ),
          ),
        ),
      ),
    );
  }
}

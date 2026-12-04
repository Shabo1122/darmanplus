import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/patient/repository/medicines_interest_repository.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MedicinesAnnouncementScreen extends StatefulWidget {
  const MedicinesAnnouncementScreen({
    super.key,
    required this.patientId,
    required this.onLogin,
  });

  final String? patientId;
  final VoidCallback onLogin;

  @override
  State<MedicinesAnnouncementScreen> createState() =>
      _MedicinesAnnouncementScreenState();
}

class _MedicinesAnnouncementScreenState
    extends State<MedicinesAnnouncementScreen> {
  String? _savedFor;

  Future<void> _openInterest() async {
    final patientId = widget.patientId;
    if (patientId == null) {
      widget.onLogin();
      return;
    }
    final repository = MedicinesInterestRepository(
      Supabase.instance.client,
      patientId,
    );
    final saved = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: _MedicinesInterestSheet(repository: repository),
        ),
      ),
    );
    if (mounted && saved == true && widget.patientId == patientId) {
      setState(() => _savedFor = patientId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final saved = widget.patientId != null && _savedFor == widget.patientId;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 15),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              spacing: 10,
              children: [
                const V2Artwork('store_mark', width: 44),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            strings['store'],
                            style: v2Type(
                              16,
                              21,
                              weight: FontWeight.w500,
                              tracking: -3,
                              percent: true,
                              color: V2Colors.strongInk,
                            ),
                          ),
                          V2VerificationBadge(label: strings['verifiedBy']),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        strings['delivery'],
                        style: v2Type(13, 17, color: V2Colors.secondaryInk),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: V2ChatWallpaper(
            state: V2WallpaperState.medicines,
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 24, 18, 24),
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 488),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: V2Colors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: V2Colors.sheetSeparator),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                4,
                                3,
                                4,
                                12,
                              ),
                              child: Text(
                                strings['comingSoon'],
                                style: v2Type(
                                  24,
                                  30,
                                  weight: FontWeight.w500,
                                  tracking: -3,
                                  percent: true,
                                  color: V2Colors.strongInk,
                                ),
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 8,
                              children: [
                                for (final category in const [
                                  'medicines',
                                  'cosmetics',
                                ])
                                  Expanded(
                                    child: _CategoryPhoto(
                                      asset:
                                          'assets/v2/store/$category-photo.jpg',
                                      label: strings[category],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Divider(height: 1, color: V2Colors.neutral),
                            Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                4,
                                14,
                                4,
                                12,
                              ),
                              child: Semantics(
                                liveRegion: saved,
                                child: Text(
                                  strings[saved
                                      ? 'medicinesInterestSaved'
                                      : 'medicinesInterestPrompt'],
                                  style: v2Type(14, 19, color: V2Colors.detail),
                                ),
                              ),
                            ),
                            V2PrimaryButton(
                              label:
                                  strings[saved
                                      ? 'medicinesInterestEdit'
                                      : widget.patientId == null
                                      ? 'medicinesInterestLogin'
                                      : 'medicinesInterestAction'],
                              onPressed: _openInterest,
                              fill: saved ? V2Colors.field : V2Colors.brand,
                              foreground: saved
                                  ? V2Colors.ink
                                  : V2Colors.surface,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryPhoto extends StatelessWidget {
  const _CategoryPhoto({required this.asset, required this.label});

  final String asset;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: .84,
          child: Image.asset(
            asset,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 8, 4, 0),
        child: Text(label, style: v2Type(14, 19, weight: FontWeight.w500)),
      ),
    ],
  );
}

class _MedicinesInterestSheet extends StatefulWidget {
  const _MedicinesInterestSheet({required this.repository});

  final MedicinesInterestRepository repository;

  @override
  State<_MedicinesInterestSheet> createState() =>
      _MedicinesInterestSheetState();
}

class _MedicinesInterestSheetState extends State<_MedicinesInterestSheet> {
  final _city = TextEditingController();
  final _needs = <MedicinesNeed>{};
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _saveFailed = false;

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
        _needs.addAll(interest.needs);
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
    if (_saving || _needs.isEmpty || _city.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await widget.repository.save(
        MedicinesInterest(city: _city.text, needs: _needs),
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
                  Wrap(
                    spacing: 7,
                    runSpacing: 2,
                    children: [
                      for (final need in MedicinesNeed.values)
                        FilterChip(
                          label: Text(strings[need.labelKey]),
                          labelStyle: v2Type(14, 19),
                          selected: _needs.contains(need),
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          backgroundColor: V2Colors.field,
                          selectedColor: V2Colors.paleBlue,
                          onSelected: _saving
                              ? null
                              : (selected) => setState(() {
                                  if (selected) {
                                    _needs.add(need);
                                  } else {
                                    _needs.remove(need);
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
                  if (_saveFailed)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          strings['medicinesInterestSaveError'],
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
                        _saving || _needs.isEmpty || _city.text.trim().isEmpty
                        ? null
                        : _save,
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

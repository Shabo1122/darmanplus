import 'package:darmaan/core/models/doctor_spoken_language.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_spoken_languages_repository.dart';
import 'package:flutter/material.dart';

class DoctorSpokenLanguageChoices extends StatelessWidget {
  const DoctorSpokenLanguageChoices({
    super.key,
    required this.selection,
    required this.onChange,
  });

  final Set<String> selection;
  final ValueChanged<String>? onChange;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    const order = [
      DoctorSpokenLanguage.persian,
      DoctorSpokenLanguage.urdu,
      DoctorSpokenLanguage.balochi,
      DoctorSpokenLanguage.english,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings['spokenLanguages'],
          style: v2Type(
            14,
            19,
            weight: FontWeight.w500,
            tracking: -2.6,
            percent: true,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          strings['spokenLanguagesHint'],
          style: v2Type(13, 18, color: V2Colors.muted),
        ),
        const SizedBox(height: 11),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 13,
            runSpacing: 7,
            children: [
              for (final language in order)
                SizedBox(
                  width: (box.maxWidth - 13) / 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: V2Tap(
                      label: language.label,
                      selected: selection.contains(language.code),
                      onTap: onChange == null
                          ? null
                          : () => onChange!(language.code),
                      radius: 19.5,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 46),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selection.contains(language.code)
                              ? V2Colors.selectedLanguage
                              : V2Colors.neutral,
                          borderRadius: BorderRadius.circular(19.5),
                        ),
                        child: Text(
                          language.label,
                          textAlign: TextAlign.center,
                          textDirection:
                              language == DoctorSpokenLanguage.english
                              ? TextDirection.ltr
                              : TextDirection.rtl,
                          style: v2Type(
                            14,
                            22,
                            weight: FontWeight.w500,
                            arabicScript:
                                language != DoctorSpokenLanguage.english,
                            color: selection.contains(language.code)
                                ? V2Colors.brand
                                : V2Colors.strongInk,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class DoctorSpokenLanguagesEditor extends StatefulWidget {
  const DoctorSpokenLanguagesEditor({super.key, this.repository});

  final DoctorSpokenLanguagesRepository? repository;

  @override
  State<DoctorSpokenLanguagesEditor> createState() =>
      _DoctorSpokenLanguagesEditorState();
}

class _DoctorSpokenLanguagesEditorState
    extends State<DoctorSpokenLanguagesEditor> {
  late final _repository =
      widget.repository ?? DoctorSpokenLanguagesRepository();
  Set<String>? _selection;
  bool _failed = false;
  bool _saving = false;
  bool _dirty = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final selection = await _repository.load();
      if (mounted) setState(() => _selection = selection);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _save() async {
    final selection = _selection;
    if (selection == null || selection.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await _repository.save(selection);
      if (mounted) setState(() => _dirty = false);
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final selection = _selection;
    if (selection == null) {
      return _failed
          ? TextButton(
              onPressed: () {
                setState(() => _failed = false);
                _load();
              },
              child: Text(
                '${strings['spokenLanguages']} · ${strings['retry']}',
              ),
            )
          : const Center(child: CircularProgressIndicator());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DoctorSpokenLanguageChoices(
          selection: selection,
          onChange: _saving
              ? null
              : (code) => setState(() {
                  _dirty = true;
                  final next = {..._selection!};
                  if (!next.add(code)) next.remove(code);
                  _selection = next;
                }),
        ),
        if (_saveFailed) Text(strings['saveLanguageError']),
        if (_dirty && selection.isEmpty) Text(strings['chooseLanguageError']),
        if (_saving) const LinearProgressIndicator(),
        if (_dirty) ...[
          const SizedBox(height: 8),
          V2PrimaryButton(
            label: strings['saveLanguages'],
            onPressed: selection.isEmpty || _saving ? null : _save,
          ),
        ],
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'foundation.dart';
import 'localization.dart';

class V2ConsultationRating extends StatefulWidget {
  const V2ConsultationRating._({
    required this.doctorName,
    required this.onSubmit,
    required this.allowSkip,
  });

  final String? doctorName;
  final Future<void> Function(int rating, String review) onSubmit;
  final bool allowSkip;

  static Future<void> show(
    BuildContext context, {
    String? doctorName,
    required Future<void> Function(int rating, String review) onSubmit,
    bool allowSkip = false,
  }) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: .5),
    builder: (_) => V2Localized(
      child: V2Surface(
        child: V2ConsultationRating._(
          doctorName: doctorName,
          onSubmit: onSubmit,
          allowSkip: allowSkip,
        ),
      ),
    ),
  );

  @override
  State<V2ConsultationRating> createState() => _V2ConsultationRatingState();
}

class _V2ConsultationRatingState extends State<V2ConsultationRating> {
  final _review = TextEditingController();
  int _rating = 0;
  bool _submitting = false;
  bool _error = false;

  Future<void> _submit() async {
    if (_submitting || _rating == 0) return;
    setState(() {
      _submitting = true;
      _error = false;
    });
    try {
      await widget.onSubmit(_rating, _review.text);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final name = widget.doctorName;
    return Dialog(
      backgroundColor: V2Colors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(
              name == null
                  ? strings['ratingPrompt']
                  : strings['ratingTitle'].replaceFirst('{name}', name),
              textAlign: TextAlign.center,
              style: v2Type(
                20,
                26,
                weight: FontWeight.w500,
                tracking: -4,
                percent: true,
              ),
            ),
            Text(
              strings['ratingHelp'],
              textAlign: TextAlign.center,
              style: v2Type(14, 20, color: V2Colors.detail),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (var value = 1; value <= 5; value++)
                  V2Tap(
                    label: strings['ratingOutOfFive'].replaceFirst(
                      '{stars}',
                      '$value',
                    ),
                    selected: value == _rating,
                    onTap: _submitting
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            setState(() => _rating = value);
                          },
                    child: SizedBox.square(
                      dimension: V2Metrics.touch,
                      child: Center(
                        child: value <= _rating
                            ? const V2Artwork('review_star', width: 28)
                            : const Icon(
                                Icons.star_border_rounded,
                                size: 28,
                                color: V2Colors.detail,
                              ),
                      ),
                    ),
                  ),
              ],
            ),
            TextField(
              controller: _review,
              enabled: !_submitting,
              minLines: 2,
              maxLines: 5,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              style: v2Type(14, 20),
              decoration: InputDecoration(
                hintText: strings['ratingComment'],
                hintStyle: v2Type(13, 18, color: V2Colors.detail),
                filled: true,
                fillColor: V2Colors.field,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (_error)
              Semantics(
                liveRegion: true,
                child: Text(
                  strings['ratingSubmitError'],
                  style: v2Type(13, 18),
                ),
              ),
            if (_submitting) const LinearProgressIndicator(),
            V2PrimaryButton(
              label: strings['ratingSubmit'],
              onPressed: _rating == 0 || _submitting ? null : _submit,
            ),
            if (widget.allowSkip)
              TextButton(
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(),
                child: Text(
                  strings['ratingSkip'],
                  style: v2Type(14, 20, color: V2Colors.detail),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

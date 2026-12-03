import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'foundation.dart';
import 'localization.dart';

class V2GuestProfile extends StatelessWidget {
  const V2GuestProfile({
    super.key,
    required this.onBack,
    required this.onLogin,
    this.languageAction,
  });
  final VoidCallback onBack;
  final VoidCallback onLogin;
  final Widget? languageAction;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return Column(
      children: [
        V2AccountBar(
          title: strings['profile'],
          backLabel: strings['back'],
          onBack: onBack,
          trailing: languageAction,
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  V2GuestProfilePrompt(
                    title: strings['guestTitle'],
                    description: strings['guestDescription'],
                  ),
                  const SizedBox(height: 20),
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

class V2GuestProfilePrompt extends StatelessWidget {
  const V2GuestProfilePrompt({
    super.key,
    required this.title,
    required this.description,
    this.icon = const V2Artwork('guest_profile', width: 30),
    this.iconFill = V2Colors.paleBlue,
  });

  final String title;
  final String description;
  final Widget icon;
  final Color iconFill;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 64,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: iconFill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: icon,
      ),
      const SizedBox(height: 24),
      Text(
        title,
        textAlign: TextAlign.center,
        style: v2Type(
          21,
          27,
          weight: FontWeight.w500,
          tracking: -2,
          percent: true,
        ),
      ),
      const SizedBox(height: 10),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 277),
        child: Text(
          description,
          textAlign: TextAlign.center,
          style: v2Type(
            15,
            21,
            tracking: -1,
            percent: true,
            color: V2Colors.ink.withValues(alpha: .69),
          ),
        ),
      ),
    ],
  );
}

/// Approved 28 dp sheet shell. The application owns navigation and auth.
class V2SheetSurface extends StatelessWidget {
  const V2SheetSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: V2Colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(V2Metrics.sheetRadius),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class V2AccountBar extends StatelessWidget {
  const V2AccountBar({
    super.key,
    required this.title,
    required this.backLabel,
    required this.onBack,
    this.titleStyle,
    this.separatorColor,
    this.separatorGap = 0,
    this.trailing,
  });

  final String title;
  final String backLabel;
  final VoidCallback onBack;
  final TextStyle? titleStyle;
  final Color? separatorColor;
  final double separatorGap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.only(
          start: 16,
          end: 16,
          top: 6,
          bottom: 6,
        ),
        child: Row(
          spacing: 3,
          children: [
            V2IconAction(
              label: backLabel,
              onPressed: onBack,
              art: const V2Artwork('header_back', width: 22, directional: true),
            ),
            Expanded(
              child: Text(
                title,
                style:
                    titleStyle ??
                    v2Type(
                      20,
                      26,
                      weight: FontWeight.w500,
                      tracking: -4,
                      percent: true,
                    ),
              ),
            ),
            if (trailing case final action?) action,
          ],
        ),
      ),
      SizedBox(height: separatorGap),
      SizedBox(
        width: double.infinity,
        height: 1,
        child: ColoredBox(color: separatorColor ?? V2Colors.sheetSeparator),
      ),
    ],
  );
}

class V2AuthSheet extends StatelessWidget {
  const V2AuthSheet({
    super.key,
    required this.title,
    required this.phoneLabel,
    required this.countryLabel,
    required this.countryCode,
    required this.number,
    required this.sendLabel,
    required this.registerLabel,
    required this.closeLabel,
    required this.onClose,
    required this.onCountry,
    required this.onSend,
    required this.onRegister,
    this.phoneHint,
    this.phoneFocus,
    this.inputFormatters,
    this.error,
    this.busy = false,
  });

  final String title;
  final String phoneLabel;
  final String countryLabel;
  final String countryCode;
  final TextEditingController number;
  final String sendLabel;
  final String registerLabel;
  final String closeLabel;
  final VoidCallback onClose;
  final VoidCallback onCountry;
  final VoidCallback? onSend;
  final VoidCallback onRegister;
  final String? phoneHint;
  final FocusNode? phoneFocus;
  final List<TextInputFormatter>? inputFormatters;
  final String? error;
  final bool busy;

  static Color get scrim => V2Colors.ink.withValues(alpha: .28);

  @override
  Widget build(BuildContext context) => V2SheetSurface(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          V2AuthSheetHeading(
            title: title,
            closeLabel: closeLabel,
            onClose: onClose,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  phoneLabel,
                  style: v2Type(
                    14,
                    19,
                    weight: FontWeight.w500,
                    tracking: -2.5999999046325684,
                    percent: true,
                  ),
                ),
                const SizedBox(height: 7),
                V2PhoneInput(
                  countryCode: countryCode,
                  countryLabel: countryLabel,
                  phoneLabel: phoneLabel,
                  controller: number,
                  onCountry: onCountry,
                  hint: phoneHint,
                  focusNode: phoneFocus,
                  inputFormatters: inputFormatters,
                  onSubmitted: onSend == null ? null : (_) => onSend!(),
                ),
                if (error case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        message,
                        style: v2Type(
                          12,
                          16,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                SizedBox(height: error == null ? 45 : 13),
                if (busy)
                  const SizedBox(
                    height: 50,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  V2PrimaryButton(label: sendLabel, onPressed: onSend),
                const SizedBox(height: 16),
                V2Tap(
                  label: registerLabel,
                  onTap: busy ? null : onRegister,
                  radius: 9,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Center(
                      child: Text(
                        registerLabel,
                        textAlign: TextAlign.center,
                        style: v2Type(
                          15,
                          21,
                          weight: FontWeight.w500,
                          tracking: -2.5999999046325684,
                          percent: true,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 33),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class V2AuthSheetHeading extends StatelessWidget {
  const V2AuthSheetHeading({
    super.key,
    required this.title,
    required this.closeLabel,
    required this.onClose,
    this.contentSpacing = 24,
    this.showHandle = true,
  });

  final String title;
  final String closeLabel;
  final VoidCallback? onClose;
  final double contentSpacing;
  final bool showHandle;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (showHandle) ...[
        const SizedBox(height: 10),
        Container(
          width: 32,
          height: 4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: V2Colors.ink.withValues(alpha: .17),
          ),
        ),
      ],
      Padding(
        padding: EdgeInsetsDirectional.fromSTEB(24, 0, 17, contentSpacing),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                title,
                style: v2Type(
                  22,
                  28,
                  weight: FontWeight.w500,
                  tracking: -2,
                  percent: true,
                ),
              ),
            ),
            if (onClose == null)
              const SizedBox.square(dimension: 50)
            else
              V2IconAction(
                label: closeLabel,
                onPressed: onClose,
                visualSize: 34,
                extent: 50,
                fill: V2Colors.neutral,
                art: const V2Artwork('auth_close', width: 20),
              ),
          ],
        ),
      ),
    ],
  );
}

class V2PhoneInput extends StatelessWidget {
  const V2PhoneInput({
    super.key,
    required this.countryCode,
    required this.countryLabel,
    required this.phoneLabel,
    required this.controller,
    required this.onCountry,
    this.hint,
    this.focusNode,
    this.inputFormatters,
    this.onSubmitted,
  });

  final String countryCode;
  final String countryLabel;
  final String phoneLabel;
  final TextEditingController controller;
  final VoidCallback onCountry;
  final String? hint;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final type = v2Type(16, 22, tracking: -.6499999761581421, percent: true);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        decoration: BoxDecoration(
          color: V2Colors.neutral,
          borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
        ),
        child: Row(
          children: [
            V2Tap(
              label: countryLabel,
              onTap: onCountry,
              radius: 9,
              child: Container(
                constraints: const BoxConstraints(minWidth: 105, minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  spacing: 10,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(countryCode, style: type),
                    const V2Artwork('country_expand', width: 19),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 2),
            SizedBox(
              width: 1,
              height: 28,
              child: ColoredBox(color: V2Colors.sheetSeparator),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: V2Field(
                controller: controller,
                focusNode: focusNode,
                inputFormatters: inputFormatters,
                onSubmitted: onSubmitted,
                hint: hint,
                placeholderStyle: v2Type(16, 22, color: V2Colors.muted),
                style: type,
                keyboardType: TextInputType.phone,
                semanticLabel: phoneLabel,
                direction: TextDirection.ltr,
                action: TextInputAction.done,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class V2OnboardingInput extends StatelessWidget {
  const V2OnboardingInput({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.focusNode,
    this.error,
    this.enabled = true,
    this.labelGap = 6,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? error;
  final bool enabled;
  final double labelGap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: v2Type(
          14,
          19,
          weight: FontWeight.w500,
          tracking: -2.5999999046325684,
          percent: true,
        ),
      ),
      SizedBox(height: labelGap),
      Container(
        constraints: const BoxConstraints(minHeight: 54),
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: V2Colors.neutral,
          borderRadius: BorderRadius.circular(15),
        ),
        child: V2Field(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          hint: hint,
          semanticLabel: label,
          capitalization: TextCapitalization.words,
          action: TextInputAction.done,
          style: v2Type(16, 22, tracking: -.6499999761581421, percent: true),
          placeholderStyle: v2Type(
            16,
            22,
            tracking: -.6499999761581421,
            percent: true,
            color: V2Colors.ink.withValues(alpha: .69),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        ),
      ),
      if (error case final message?) V2FormError(message),
    ],
  );
}

class V2FormError extends StatelessWidget {
  const V2FormError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: v2Type(12, 16, color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}

class V2OnboardingAction extends StatelessWidget {
  const V2OnboardingAction({
    super.key,
    required this.title,
    required this.leading,
    required this.onTap,
    this.detail,
  });

  final String title;
  final String? detail;
  final Widget leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => V2Tap(
    onTap: onTap,
    label: title,
    radius: 15,
    child: Container(
      constraints: const BoxConstraints(minHeight: 59),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 13, 7),
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        spacing: 12,
        children: [
          leading,
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: v2Type(
                    16,
                    22,
                    tracking: -.6499999761581421,
                    percent: true,
                  ),
                ),
                if (detail case final text?)
                  Text(
                    text,
                    style: v2Type(
                      13,
                      18,
                      tracking: -1,
                      percent: true,
                      color: V2Colors.ink.withValues(alpha: .69),
                    ),
                  ),
              ],
            ),
          ),
          const V2Artwork(
            'onboarding_photo_next',
            width: 21,
            directional: true,
          ),
        ],
      ),
    ),
  );
}

/// Stops at the confirmation boundary. The caller owns all account actions.
class V2ConfirmationSheet extends StatelessWidget {
  const V2ConfirmationSheet({
    super.key,
    required this.title,
    required this.description,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    required this.icon,
    this.destructive = false,
  });

  final String title;
  final String description;
  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final Widget icon;
  final bool destructive;

  static Future<bool?> show(
    BuildContext context, {
    required String titleKey,
    required String descriptionKey,
    required String confirmKey,
    String cancelKey = 'cancel',
    required Widget icon,
    bool destructive = false,
  }) => showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: V2AuthSheet.scrim,
    builder: (_) => V2Localized(
      child: V2Surface(
        child: Builder(
          builder: (sheetContext) {
            final strings = V2Strings.of(sheetContext);
            return V2ConfirmationSheet(
              title: strings[titleKey],
              description: strings[descriptionKey],
              cancelLabel: strings[cancelKey],
              confirmLabel: strings[confirmKey],
              onCancel: () => Navigator.of(sheetContext).pop(false),
              onConfirm: () => Navigator.of(sheetContext).pop(true),
              icon: icon,
              destructive: destructive,
            );
          },
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const destructiveInk = Color(0xffa03027);
    return V2SheetSurface(
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.fromSTEB(
          24,
          23,
          24,
          30 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 45,
              height: 45,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: destructive
                    ? destructiveInk.withValues(alpha: .08)
                    : V2Colors.neutral,
                borderRadius: BorderRadius.circular(14),
              ),
              child: icon,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: v2Type(
                20,
                26,
                weight: FontWeight.w500,
                tracking: -2,
                percent: true,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: v2Type(
                15,
                21,
                tracking: -.6499999761581421,
                percent: true,
                color: V2Colors.ink.withValues(alpha: .69),
              ),
            ),
            SizedBox(height: destructive ? 21 : 23),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  flex: 154,
                  child: V2PrimaryButton(
                    label: cancelLabel,
                    onPressed: onCancel,
                    fill: V2Colors.neutral,
                    foreground: V2Colors.ink,
                    tracking: -2.5999999046325684,
                  ),
                ),
                Expanded(
                  flex: 181,
                  child: V2PrimaryButton(
                    label: confirmLabel,
                    onPressed: onConfirm,
                    fill: destructive ? destructiveInk : V2Colors.brand,
                    tracking: -2.5999999046325684,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

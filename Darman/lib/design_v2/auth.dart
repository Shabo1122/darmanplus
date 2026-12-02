import 'package:flutter/material.dart';

import 'foundation.dart';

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
  });

  final String title;
  final String backLabel;
  final VoidCallback onBack;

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
                style: v2Type(
                  20,
                  26,
                  weight: FontWeight.w500,
                  tracking: -4,
                  percent: true,
                ),
              ),
            ),
          ],
        ),
      ),
      SizedBox(
        width: double.infinity,
        height: 1,
        child: ColoredBox(color: V2Colors.sheetSeparator),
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

  static Color get scrim => V2Colors.ink.withValues(alpha: .28);

  @override
  Widget build(BuildContext context) => V2SheetSurface(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: V2Colors.ink.withValues(alpha: .17),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 17, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: v2Type(
                      25,
                      32,
                      weight: FontWeight.w500,
                      tracking: -4,
                      percent: true,
                    ),
                  ),
                ),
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
                ),
                const SizedBox(height: 45),
                V2PrimaryButton(label: sendLabel, onPressed: onSend),
                const SizedBox(height: 16),
                V2Tap(
                  label: registerLabel,
                  onTap: onRegister,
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

class V2PhoneInput extends StatelessWidget {
  const V2PhoneInput({
    super.key,
    required this.countryCode,
    required this.countryLabel,
    required this.phoneLabel,
    required this.controller,
    required this.onCountry,
  });

  final String countryCode;
  final String countryLabel;
  final String phoneLabel;
  final TextEditingController controller;
  final VoidCallback onCountry;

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
                22,
                28,
                weight: FontWeight.w500,
                tracking: -4,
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

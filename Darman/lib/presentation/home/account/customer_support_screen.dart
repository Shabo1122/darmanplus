import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomerSupportScreen extends StatelessWidget {
  const CustomerSupportScreen({super.key});

  static void open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CustomerSupportScreen()),
    );
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    try {
      if (await launchUrl(
        Uri.https('wa.me', '/923335540708'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // The device may have no app that can open the link.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(V2Strings.of(context)['whatsAppOpenError'])),
      );
    }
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
              title: strings['customerSupport'],
              backLabel: strings['back'],
              onBack: () => Navigator.maybePop(context),
              separatorGap: 2,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                children: [
                  Container(
                    constraints: const BoxConstraints(minHeight: 175),
                    padding: const EdgeInsets.fromLTRB(17, 17, 17, 18),
                    decoration: BoxDecoration(
                      color: V2Colors.neutral,
                      borderRadius: BorderRadius.circular(21),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: V2Colors.paleBlue,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: const SizedBox.square(
                            dimension: 54,
                            child: Center(
                              child: V2Artwork('support_agent', width: 26),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          strings['chatWithDarman'],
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
                          strings['whatsAppSupportDetail'],
                          style: v2Type(
                            15,
                            21,
                            tracking: -.65,
                            percent: true,
                            color: V2Colors.ink.withValues(alpha: .69),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  V2PrimaryButton(
                    label: strings['openWhatsApp'],
                    labelStyle: v2Type(
                      18,
                      25,
                      weight: FontWeight.w500,
                      tracking: -2.6,
                      percent: true,
                    ),
                    leading: const V2Artwork('support_whatsapp', width: 19),
                    onPressed: () => _openWhatsApp(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

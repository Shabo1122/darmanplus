import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/utils/account_deletion_request.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/profile.dart';
import 'package:url_launcher/url_launcher.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({
    super.key,
    required this.user,
    required this.onLogout,
    this.isLoggingOut = false,
  });

  final UserModel user;
  final Future<void> Function() onLogout;
  final bool isLoggingOut;

  Future<void> _openLegalPage(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (_) {
      // The message below handles devices without a browser as well.
    }
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(V2Strings.of(context)['legalPageOpenError'])),
      );
    }
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _buildAccount)),
  );

  Widget _buildAccount(BuildContext context) {
    final strings = V2Strings.of(context);
    final accountType = user.role == UserRole.doctor ? 'Doctor' : 'Patient';
    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: SafeArea(
        child: Column(
          children: [
            V2AccountBar(
              title: strings['accountSettings'],
              backLabel: strings['back'],
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 27, 24, 24),
                children: [
                  _sectionTitle(strings['privacyAndTerms']),
                  V2ProfileDestination(
                    title: strings['privacyPolicy'],
                    description: strings['privacyDescription'],
                    icon: const V2Artwork('profile_privacy', width: 21),
                    trailing: const V2Artwork('profile_outbound', width: 19),
                    onTap: () => _openLegalPage(
                      context,
                      'https://darman-web.vercel.app/privacy-policy',
                    ),
                  ),
                  V2ProfileDestination(
                    title: strings['terms'],
                    description: strings['termsDescription'],
                    icon: const V2Artwork('profile_terms', width: 21),
                    trailing: const V2Artwork('profile_outbound', width: 19),
                    divider: false,
                    onTap: () => _openLegalPage(
                      context,
                      'https://darman-web.vercel.app/terms-and-conditions',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: V2Colors.sheetSeparator),
                  const SizedBox(height: 22),
                  _sectionTitle(strings['accountAccess']),
                  V2ProfileDestination(
                    title: strings[isLoggingOut ? 'signingOut' : 'signOut'],
                    description: strings['signOutDescription'],
                    icon: const V2Artwork('profile_logout', width: 21),
                    onTap: isLoggingOut ? null : onLogout,
                  ),
                  V2ProfileDestination(
                    title: strings['deleteAccount'],
                    description: strings['deleteDescription'],
                    icon: const V2Artwork('profile_delete', width: 21),
                    destructive: true,
                    divider: false,
                    onTap: () => requestAccountDeletion(
                      context,
                      accountType: accountType,
                      fullName: user.name,
                      phoneNumber: user.phone,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      title,
      style: v2Type(
        18,
        24,
        weight: FontWeight.w500,
        tracking: -2.5999999046325684,
        percent: true,
      ),
    ),
  );
}

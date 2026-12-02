import 'package:flutter/material.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const String accountDeletionSupportEmail = 'contact@findus.com.pk';

Future<void> requestAccountDeletion(
  BuildContext context, {
  required String accountType,
  required String fullName,
  String? phoneNumber,
}) async {
  final confirmed = await V2ConfirmationSheet.show(
    context,
    titleKey: 'deleteQuestion',
    descriptionKey: 'deleteWarning',
    confirmKey: 'continue',
    icon: const V2Artwork('profile_delete', width: 21),
    destructive: true,
  );

  if (confirmed != true || !context.mounted) return;

  final phone = phoneNumber?.trim();
  final body = <String>[
    'Hello Darman Support,',
    '',
    'I want to permanently delete my Darman account.',
    '',
    'Full name: ${fullName.trim()}',
    'Registered phone number: ${phone?.isNotEmpty == true ? phone : 'Not available'}',
    'Account type: $accountType',
    '',
    'I understand that account deletion is permanent.',
  ].join('\n');
  const subject = 'Darman account deletion request';
  final uri = Uri.parse(
    'mailto:$accountDeletionSupportEmail'
    '?subject=${Uri.encodeComponent(subject)}'
    '&body=${Uri.encodeComponent(body)}',
  );

  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (opened || !context.mounted) return;
  } catch (_) {
    // The fallback below gives the user a usable contact when no mail app exists.
  }

  await Clipboard.setData(
    const ClipboardData(text: accountDeletionSupportEmail),
  );
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'No email app was found. The Darman support email was copied.',
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

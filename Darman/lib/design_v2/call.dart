import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'foundation.dart';
import 'localization.dart';

class V2CallInvitation extends StatelessWidget {
  const V2CallInvitation({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.verified,
    required this.incoming,
    required this.reconnecting,
    required this.onDismiss,
    this.onAccept,
    this.joining = false,
  });

  final String name;
  final String? avatarUrl;
  final bool verified;
  final bool incoming;
  final bool reconnecting;
  final bool joining;
  final VoidCallback? onDismiss;
  final VoidCallback? onAccept;

  @override
  Widget build(BuildContext context) {
    return V2Localized(
      child: V2Surface(child: Builder(builder: _build)),
    );
  }

  Widget _build(BuildContext context) {
    final strings = V2Strings.of(context);
    final status = reconnecting
        ? strings['callReconnecting']
        : joining
        ? strings['callJoining']
        : strings[incoming ? 'callIncoming' : 'callRinging'];
    final photo = avatarUrl?.trim();
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            padding: const EdgeInsets.all(V2Metrics.edge),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (bounds.maxHeight - 2 * V2Metrics.edge).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    strings['video'],
                    textAlign: TextAlign.center,
                    style: v2Type(16, 22, weight: FontWeight.w600),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      spacing: 12,
                      children: [
                        V2Avatar(
                          diameter: 112,
                          image: photo == null || photo.isEmpty
                              ? null
                              : CachedNetworkImageProvider(photo),
                          fallback: const V2Artwork(
                            'profile',
                            width: 48,
                            tint: V2Colors.detail,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                textAlign: TextAlign.center,
                                style: v2Type(26, 32, weight: FontWeight.w600),
                              ),
                            ),
                            if (verified)
                              V2VerificationBadge(label: strings['verified']),
                          ],
                        ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            status,
                            textAlign: TextAlign.center,
                            style: v2Type(15, 22, color: V2Colors.detail),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (joining)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    )
                  else
                    Column(
                      spacing: 10,
                      children: [
                        if (incoming)
                          V2PrimaryButton(
                            label: strings['callAccept'],
                            onPressed: onAccept,
                            leading: const V2Artwork(
                              'video',
                              width: 19,
                              tint: V2Colors.surface,
                            ),
                          ),
                        V2PrimaryButton(
                          label:
                              strings[incoming ? 'callDecline' : 'callCancel'],
                          onPressed: onDismiss,
                          fill: V2Colors.neutral,
                          foreground: Theme.of(context).colorScheme.error,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

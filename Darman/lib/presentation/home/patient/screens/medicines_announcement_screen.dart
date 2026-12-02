import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/material.dart';

/// The shelf is a static illustration of the approved announcement.
class MedicinesAnnouncementScreen extends StatelessWidget {
  const MedicinesAnnouncementScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 24),
          child: Row(
            spacing: 6,
            children: [
              V2IconAction(
                label: strings['back'],
                onPressed: onBack,
                extent: 44,
                art: const V2Artwork('chat_back', width: 21, directional: true),
              ),
              const V2Artwork('store_mark', width: 44),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 1),
                    Text(
                      strings['delivery'],
                      style: v2Type(
                        13,
                        17,
                        tracking: -1,
                        percent: true,
                        color: V2Colors.ink.withValues(alpha: .69),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: V2ChatWallpaper(
            state: V2WallpaperState.medicines,
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 30, 24, 24),
              children: [
                Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 344),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: V2Colors.surface,
                        borderRadius: BorderRadiusDirectional.only(
                          topStart: Radius.circular(16),
                          topEnd: Radius.circular(16),
                          bottomStart: Radius.circular(5),
                          bottomEnd: Radius.circular(16),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings['comingSoon'],
                              style: v2Type(
                                21,
                                26,
                                weight: FontWeight.w500,
                                tracking: -3,
                                percent: true,
                                color: V2Colors.strongInk,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final category in [
                                    'medicines',
                                    'cosmetics',
                                  ])
                                    Expanded(
                                      child: Column(
                                        children: [
                                          Image.asset(
                                            'assets/v2/store/$category.png',
                                            excludeFromSemantics: true,
                                            fit: BoxFit.contain,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            strings[category],
                                            textAlign: TextAlign.center,
                                            style: v2Type(
                                              15,
                                              20,
                                              weight: FontWeight.w500,
                                              color: V2Colors.strongInk,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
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

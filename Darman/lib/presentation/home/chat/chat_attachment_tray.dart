import 'dart:async';
import 'dart:typed_data';

import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

class ChatAttachmentTray extends StatefulWidget {
  const ChatAttachmentTray({
    super.key,
    required this.expanded,
    required this.onExpand,
    required this.onCollapse,
    required this.onCamera,
    required this.onGallery,
    required this.onDocument,
    required this.onPhoto,
  });

  final bool expanded;
  final VoidCallback onExpand;
  final VoidCallback onCollapse;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onDocument;
  final ValueChanged<AssetEntity> onPhoto;

  @override
  State<ChatAttachmentTray> createState() => _ChatAttachmentTrayState();
}

class _ChatAttachmentTrayState extends State<ChatAttachmentTray>
    with WidgetsBindingObserver {
  static const _pageSize = 48;
  static const _permissions = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.image,
      mediaLocation: false,
    ),
  );

  final _photos = <AssetEntity>[];
  PermissionState? _permission;
  int _page = 0;
  bool _hasMore = true;
  bool _working = false;
  bool _failed = false;
  bool _requestedAccess = false;
  double _compactDrag = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load(reset: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load(reset: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load({bool reset = false, bool requestAccess = false}) async {
    if (_working || (!reset && !_hasMore)) return;
    setState(() {
      _working = true;
      _failed = false;
      if (requestAccess) _requestedAccess = true;
    });
    try {
      final permission = requestAccess
          ? await PhotoManager.requestPermissionExtend(
              requestOption: _permissions,
            )
          : await PhotoManager.getPermissionState(requestOption: _permissions);
      if (!mounted) return;
      final page = reset ? 0 : _page;
      final photos = permission.hasAccess
          ? await PhotoManager.getAssetListPaged(
              page: page,
              pageCount: _pageSize,
              type: RequestType.image,
            )
          : const <AssetEntity>[];
      if (!mounted) return;
      setState(() {
        _permission = permission;
        if (reset) _photos.clear();
        _photos.addAll(photos);
        _page = page + 1;
        _hasMore = photos.length == _pageSize;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final count = widget.expanded ? _photos.length : _photos.take(8).length;
    final useSystemGallery =
        _failed ||
        _permission == PermissionState.restricted ||
        (_requestedAccess && _permission == PermissionState.denied);
    return GestureDetector(
      onVerticalDragStart: widget.expanded ? null : (_) => _compactDrag = 0,
      onVerticalDragUpdate: widget.expanded
          ? null
          : (details) => _compactDrag += details.delta.dy,
      onVerticalDragEnd: widget.expanded
          ? null
          : (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (_compactDrag < -28 || velocity < -230) widget.onExpand();
              if (_compactDrag > 28 || velocity > 230) widget.onCollapse();
            },
      child: V2AttachmentSheet(
        onCamera: widget.onCamera,
        onGallery: widget.onGallery,
        onDocument: widget.onDocument,
        gallery: count == 0
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 8,
                  ),
                  child: _working
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : _permission?.hasAccess == true && !_failed
                      ? Text(
                          strings['noRecentPhotos'],
                          textAlign: TextAlign.center,
                          style: v2Type(13, 18, color: V2Colors.detail),
                        )
                      : V2Tap(
                          label:
                              strings[useSystemGallery
                                  ? 'browsePhotos'
                                  : 'allowRecentPhotos'],
                          onTap: useSystemGallery
                              ? widget.onGallery
                              : () => _load(reset: true, requestAccess: true),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              strings[useSystemGallery
                                  ? 'browsePhotos'
                                  : 'allowRecentPhotos'],
                              textAlign: TextAlign.center,
                              style: v2Type(
                                14,
                                19,
                                weight: FontWeight.w500,
                                color: V2Colors.brand,
                              ),
                            ),
                          ),
                        ),
                ),
              )
            : NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (widget.expanded &&
                      notification is ScrollUpdateNotification &&
                      notification.metrics.extentAfter < 300) {
                    unawaited(_load());
                  }
                  if (widget.expanded &&
                      notification is OverscrollNotification &&
                      notification.dragDetails != null &&
                      notification.overscroll < -12) {
                    widget.onCollapse();
                  }
                  return false;
                },
                child: GridView.builder(
                  key: PageStorageKey(widget.expanded),
                  physics: widget.expanded
                      ? const ClampingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        )
                      : const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemCount: count,
                  itemBuilder: (context, index) => _RecentPhoto(
                    key: ValueKey(_photos[index].id),
                    asset: _photos[index],
                    label: strings['recentPhoto'].replaceFirst(
                      '{number}',
                      '${index + 1}',
                    ),
                    onTap: () => widget.onPhoto(_photos[index]),
                  ),
                ),
              ),
      ),
    );
  }
}

class _RecentPhoto extends StatefulWidget {
  const _RecentPhoto({
    super.key,
    required this.asset,
    required this.label,
    required this.onTap,
  });

  final AssetEntity asset;
  final String label;
  final VoidCallback onTap;

  @override
  State<_RecentPhoto> createState() => _RecentPhotoState();
}

class _RecentPhotoState extends State<_RecentPhoto> {
  late final Future<Uint8List?> _thumbnail = widget.asset.thumbnailDataWithSize(
    const ThumbnailSize.square(196),
  );

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: ColoredBox(
      color: V2Colors.field,
      child: FutureBuilder<Uint8List?>(
        future: _thumbnail,
        builder: (context, snapshot) {
          final image = snapshot.data;
          return V2Tap(
            label: widget.label,
            onTap: widget.onTap,
            child: image != null
                ? Image.memory(image, fit: BoxFit.cover, gaplessPlayback: true)
                : const Center(
                    child: V2Artwork(
                      'attachment_gallery',
                      width: 20,
                      tint: V2Colors.muted,
                    ),
                  ),
          );
        },
      ),
    ),
  );
}

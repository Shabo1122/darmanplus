import 'dart:async';

import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show ImageOptions, MultiImagePickerOptions;

const _channelName = 'com.user.darman/chat_photo_picker';
const _selectionLimit = 10;

Future<List<XFile>> pickChatPhotosOnAndroid() =>
    (ImagePickerAndroid()..useAndroidPhotoPicker = true)
        .getMultiImageWithOptions(
          options: const MultiImagePickerOptions(
            limit: _selectionLimit,
            imageOptions: ImageOptions(
              maxWidth: 2400,
              imageQuality: 88,
              requestFullMetadata: false,
            ),
          ),
        );

class ChatAndroidAttachmentTray extends StatefulWidget {
  const ChatAndroidAttachmentTray({
    super.key,
    required this.expanded,
    required this.onExpand,
    required this.onCollapse,
    required this.onCamera,
    required this.onGallery,
    required this.onDocument,
    required this.onPhotos,
    required this.onPhotoError,
  });

  final bool expanded;
  final VoidCallback onExpand;
  final VoidCallback onCollapse;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onDocument;
  final ValueChanged<List<XFile>> onPhotos;
  final ValueChanged<bool> onPhotoError;

  @override
  State<ChatAndroidAttachmentTray> createState() =>
      _ChatAndroidAttachmentTrayState();
}

class _ChatAndroidAttachmentTrayState extends State<ChatAndroidAttachmentTray> {
  MethodChannel? _viewChannel;
  bool _available = false;
  int _selectionCount = 0;
  double _dragDistance = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_checkAvailability());
  }

  Future<void> _checkAvailability() async {
    try {
      final available = await const MethodChannel(
        _channelName,
      ).invokeMethod<bool>('isAvailable');
      if (mounted && available == true) setState(() => _available = true);
    } on MissingPluginException {
      // The standard picker remains usable without the embedded bridge.
    } on PlatformException {
      // An unavailable service must leave the Gallery action usable.
    }
  }

  @override
  void didUpdateWidget(ChatAndroidAttachmentTray oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded != widget.expanded) {
      unawaited(_updateExpansion());
    }
  }

  Future<void> _updateExpansion() async {
    try {
      await _viewChannel?.invokeMethod<void>('setExpanded', widget.expanded);
    } on PlatformException {
      if (mounted) setState(() => _available = false);
    } on MissingPluginException {
      // The platform view is being recreated.
    }
  }

  Future<void> _handlePickerEvent(MethodCall call) async {
    if (!mounted) return;
    switch (call.method) {
      case 'ready':
        await _updateExpansion();
      case 'unavailable':
        setState(() => _available = false);
      case 'copyFailed':
        widget.onPhotoError(call.arguments == true);
      case 'selectionCount':
        setState(() => _selectionCount = call.arguments as int);
      case 'selected':
        final files = (call.arguments as List<Object?>)
            .map((item) {
              final photo = item as Map<Object?, Object?>;
              final path = photo['path'] as String;
              return XFile(path, mimeType: photo['mimeType'] as String);
            })
            .toList(growable: false);
        widget.onPhotos(files);
    }
  }

  Future<void> _previewSelection() async {
    try {
      await _viewChannel?.invokeMethod<void>('previewSelection');
    } on MissingPluginException {
      if (mounted) setState(() => _available = false);
    } on PlatformException {
      if (mounted) setState(() => _available = false);
    }
  }

  @override
  void dispose() {
    _viewChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final picker = PlatformViewLink(
      viewType: _channelName,
      surfaceFactory: (context, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers: const {},
        hitTestBehavior: PlatformViewHitTestBehavior.opaque,
      ),
      onCreatePlatformView: (params) {
        _viewChannel?.setMethodCallHandler(null);
        _viewChannel = MethodChannel('$_channelName/${params.id}')
          ..setMethodCallHandler(_handlePickerEvent);
        // The picker owns a SurfaceView and needs direct composition.
        final controller = PlatformViewsService.initExpensiveAndroidView(
          id: params.id,
          viewType: _channelName,
          layoutDirection: Directionality.of(context),
          creationParams: {
            'accent': V2Colors.brand.toARGB32(),
            'limit': _selectionLimit,
            'expanded': widget.expanded,
          },
          creationParamsCodec: const StandardMessageCodec(),
        )..addOnPlatformViewCreatedListener(params.onPlatformViewCreated);
        unawaited(
          controller.create().onError<PlatformException>((_, _) {
            if (mounted) setState(() => _available = false);
          }),
        );
        return controller;
      },
    );
    return GestureDetector(
      onVerticalDragStart: _available ? (_) => _dragDistance = 0 : null,
      onVerticalDragUpdate: _available
          ? (details) => _dragDistance += details.delta.dy
          : null,
      onVerticalDragEnd: !_available
          ? null
          : (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (!widget.expanded &&
                  (_dragDistance < -28 || velocity < -230)) {
                widget.onExpand();
              } else if (_dragDistance > 28 || velocity > 230) {
                widget.onCollapse();
              }
            },
      child: V2AttachmentSheet(
        onCamera: widget.onCamera,
        onGallery: _available && !widget.expanded
            ? widget.onExpand
            : widget.onGallery,
        onDocument: widget.onDocument,
        gallery: _available
            ? Column(
                children: [
                  if (!widget.expanded && _selectionCount > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: V2PrimaryButton(
                        label: strings['previewPhotos'],
                        onPressed: _previewSelection,
                      ),
                    ),
                  Expanded(key: const ValueKey('photoPicker'), child: picker),
                ],
              )
            : Center(
                child: V2Tap(
                  label: strings['browsePhotos'],
                  onTap: widget.onGallery,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      strings['browsePhotos'],
                      style: v2Type(14, 19, color: V2Colors.brand),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

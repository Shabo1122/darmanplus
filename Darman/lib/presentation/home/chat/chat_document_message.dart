import 'package:darmaan/core/models/chat_message_model.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/chat/chat_repository.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatDocumentMessage extends StatefulWidget {
  const ChatDocumentMessage({
    super.key,
    required this.message,
    required this.repository,
    required this.mine,
  });

  final ChatMessageModel message;
  final ChatRepository repository;
  final bool mine;

  @override
  State<ChatDocumentMessage> createState() => _ChatDocumentMessageState();
}

class _ChatDocumentMessageState extends State<ChatDocumentMessage> {
  bool _downloading = false;

  String get _extension {
    final name = widget.message.fileName ?? '';

    if (!name.contains('.')) {
      return 'FILE';
    }

    return name.split('.').last.toUpperCase();
  }

  String get _fileInfo {
    final bytes = widget.message.fileSizeBytes;

    if (bytes == null || bytes <= 0) {
      return _extension;
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB • $_extension';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB • $_extension';
  }

  bool get _isPdf => _extension == 'PDF';

  Future<void> _download() async {
    if (_downloading) return;
    final strings = V2Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final originalName = widget.message.fileName?.trim();
    final name = originalName?.isNotEmpty == true
        ? originalName!.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
        : 'document';
    final mime = widget.message.mimeType?.trim();
    setState(() => _downloading = true);
    try {
      final bytes = await widget.repository.downloadMedia(
        widget.message.mediaUrl!,
      );
      if (!mounted) return;
      if (bytes.isEmpty)
        throw const ChatException('Downloaded document is empty');

      final saved = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: mime?.isNotEmpty == true ? mime! : 'application/octet-stream',
        dialogTitle: strings['downloadDocument'],
      );
      if (mounted && messenger.mounted && saved != null) {
        messenger.showSnackBar(
          SnackBar(content: Text(strings['documentSaved'])),
        );
      }
    } catch (_) {
      if (mounted && messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(strings['documentDownloadFailed'])),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = widget.mine;
    final strings = V2Strings.of(context);
    return Material(
      color: mine
          ? Colors.white.withValues(alpha: 0.12)
          : const Color(0xFFF3F5F7),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final url = await widget.repository.createSignedMediaUrl(
            widget.message.mediaUrl!,
          );

          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        },
        child: Container(
          width: 245,
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 52,
                decoration: BoxDecoration(
                  color: mine
                      ? Colors.white.withValues(alpha: 0.15)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: V2Artwork(
                  'file',
                  width: 24,
                  tint: mine
                      ? Colors.white
                      : _isPdf
                      ? const Color(0xFFD92D20)
                      : V2Colors.brand,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.message.fileName ?? strings['document'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: v2Type(
                        13,
                        17,
                        weight: FontWeight.w500,
                        color: mine ? V2Colors.surface : V2Colors.strongInk,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      _fileInfo,
                      style: v2Type(
                        10,
                        14,
                        color: mine ? Colors.white70 : V2Colors.detail,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              V2IconAction(
                label: strings['downloadDocument'],
                onPressed: _downloading ? null : _download,
                extent: 44,
                visualSize: 32,
                fill: mine
                    ? Colors.white.withValues(alpha: 0.14)
                    : V2Colors.surface,
                art: _downloading
                    ? SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: mine ? V2Colors.surface : V2Colors.brand,
                        ),
                      )
                    : V2Artwork(
                        'chat_download',
                        width: 18,
                        tint: mine ? V2Colors.surface : V2Colors.detail,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

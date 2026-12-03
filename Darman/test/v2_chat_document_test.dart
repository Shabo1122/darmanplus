import 'dart:typed_data';

import 'package:darmaan/core/models/chat_message_model.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/chat/chat_document_message.dart';
import 'package:darmaan/presentation/home/chat/chat_repository.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _SavePicker extends FilePickerPlatform {
  final files = <({String name, String mime, Uint8List bytes})>[];
  bool cancelled = false;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    files.add((name: fileName, mime: mimeType, bytes: bytes));
    return cancelled
        ? null
        : Uri.parse('content://fixture/downloads/$fileName');
  }
}

void main() {
  testWidgets('sent and received chat documents use the native save picker', (
    tester,
  ) async {
    final picker = _SavePicker();
    final originalPicker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = originalPicker);
    final pdf = Uint8List.fromList('%PDF-1.7\nfixture'.codeUnits);
    final requestedPaths = <String>[];
    var rejected = false;
    var empty = false;
    final client = (await tester.runAsync(
      () async => SupabaseClient(
        'https://fixture.invalid',
        'fixture-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.headers['authorization'], 'Bearer fixture-key');
          requestedPaths.add(request.url.path);
          if (rejected) return http.Response('{"message":"Denied"}', 403);
          return http.Response.bytes(
            empty ? [] : pdf,
            200,
            headers: {'content-type': 'application/pdf'},
          );
        }),
      ),
    ))!;
    addTearDown(client.dispose);
    final repo = ChatRepository(client: client);

    Future<void> show({required bool mine}) => tester.pumpWidget(
      MaterialApp(
        key: ValueKey(mine),
        home: V2Localized(
          child: Scaffold(
            body: Center(
              child: ChatDocumentMessage(
                mine: mine,
                repository: repo,
                message: ChatMessageModel(
                  id: 'file',
                  chatRoomId: 'room',
                  bookingId: 'booking',
                  senderId: mine ? 'sender' : 'peer',
                  type: MessageType.file,
                  status: MessageStatus.sent,
                  mediaUrl: mine
                      ? 'sender/room/file.pdf'
                      : 'peer/room/file.pdf',
                  fileName: 'test.pdf',
                  mimeType: 'application/pdf',
                  createdAt: DateTime.utc(2026),
                  updatedAt: DateTime.utc(2026),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final download = find.bySemanticsLabel('Download document');
    for (final mine in [true, false]) {
      await show(mine: mine);
      await tester.tap(download);
      await tester.pumpAndSettle();
      expect(find.text('Document saved.'), findsOneWidget);
      expect(picker.files.last.name, 'test.pdf');
      expect(picker.files.last.mime, 'application/pdf');
      expect(picker.files.last.bytes, orderedEquals(pdf));
    }
    expect(requestedPaths, [
      '/storage/v1/object/chat-media/sender/room/file.pdf',
      '/storage/v1/object/chat-media/peer/room/file.pdf',
    ]);

    await show(mine: true);
    picker.cancelled = true;
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(picker.files, hasLength(3));
    expect(find.text('Document saved.'), findsNothing);

    rejected = true;
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(find.text('Could not download this document.'), findsOneWidget);
    expect(picker.files, hasLength(3));

    await show(mine: false);
    rejected = false;
    empty = true;
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(find.text('Could not download this document.'), findsOneWidget);
    expect(picker.files, hasLength(3));
  });
}

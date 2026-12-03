import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const publicDirectoryDevelopment =
    kDebugMode && bool.fromEnvironment('DARMAN_PUBLIC_DIRECTORY');

const darmanBackendUrl = 'https://bnwvwlkiwgbtmvltzenp.supabase.co';
const darmanPublishableKey = 'sb_publishable_1Xfj4nBTsS8dkoLrlIZbTA_5h7eJEOQ';

/// The development SDK has a loopback origin, including its Realtime URL.
/// Forward only the public catalogue call, with fresh anonymous headers.
class PublicDirectoryDevelopmentClient extends http.BaseClient {
  PublicDirectoryDevelopmentClient({http.Client? transport})
    : _transport = transport ?? http.Client();

  static const sdkOrigin = 'http://127.0.0.1:9';
  static const _cataloguePath = '/functions/v1/public-doctors';
  static final _localCatalogue = Uri.parse('$sdkOrigin$_cataloguePath');
  static final _publicCatalogue = Uri.parse('$darmanBackendUrl$_cataloguePath');

  final http.Client _transport;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.method != 'POST' ||
        request.url != _localCatalogue ||
        request is! http.Request) {
      throw http.ClientException(
        'Only the public doctor directory is connected.',
      );
    }

    final body = jsonDecode(request.body);
    if (body is! Map ||
        body.keys.any((key) => key != 'specialization') ||
        (body.containsKey('specialization') &&
            (body['specialization'] is! String ||
                (body['specialization'] as String).length > 100))) {
      throw const FormatException('Invalid public directory request.');
    }

    return _transport.send(
      http.Request('POST', _publicCatalogue)
        ..followRedirects = false
        ..headers['apikey'] = darmanPublishableKey
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(body),
    );
  }

  @override
  void close() => _transport.close();

  static String? publicPhoto(Object? value) {
    if (value is! String) return null;
    final url = Uri.tryParse(value);
    if (url == null ||
        !url.hasAuthority ||
        url.userInfo.isNotEmpty ||
        !url.isScheme('https') ||
        url.origin != _publicCatalogue.origin ||
        !url.path.startsWith('/storage/v1/object/public/')) {
      return null;
    }
    return url.toString();
  }
}

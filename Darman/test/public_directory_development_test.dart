import 'dart:convert';

import 'package:darmaan/core/services/public_directory_development.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final catalogue = Uri.parse(
    '${PublicDirectoryDevelopmentClient.sdkOrigin}/functions/v1/public-doctors',
  );

  test(
    'forwards the public catalogue without session headers or redirects',
    () async {
      final client = PublicDirectoryDevelopmentClient(
        transport: MockClient((request) async {
          expect(
            request.url,
            Uri.parse('$darmanBackendUrl/functions/v1/public-doctors'),
          );
          expect(request.method, 'POST');
          expect(request.followRedirects, isFalse);
          expect(request.headers['authorization'], isNull);
          expect(request.headers['apikey'], darmanPublishableKey);
          expect(jsonDecode(request.body), {'specialization': 'Cardiology'});
          return http.Response('{"doctors":[]}', 200);
        }),
      );
      addTearDown(client.close);

      final result = await client.post(
        catalogue,
        headers: {'authorization': 'Bearer isolated-fixture'},
        body: jsonEncode({'specialization': 'Cardiology'}),
      );
      expect(result.statusCode, 200);
    },
  );

  test(
    'blocks auth, writes, other production URLs and extra body fields',
    () async {
      final client = PublicDirectoryDevelopmentClient(
        transport: MockClient((_) async => fail('Unexpected network request')),
      );
      addTearDown(client.close);

      for (final path in [
        '/auth/v1/token',
        '/functions/v1/send-whatsapp-otp',
        '/rest/v1/rpc/create_patient_booking_secure',
        '/rest/v1/users',
      ]) {
        await expectLater(
          client.post(catalogue.resolve(path)),
          throwsA(isA<http.ClientException>()),
        );
      }
      await expectLater(
        client.get(catalogue),
        throwsA(isA<http.ClientException>()),
      );
      await expectLater(
        client.post(Uri.parse('$darmanBackendUrl/functions/v1/public-doctors')),
        throwsA(isA<http.ClientException>()),
      );
      await expectLater(
        client.post(catalogue, body: '{"patient_id":"fixture"}'),
        throwsFormatException,
      );
    },
  );

  test(
    'accepts HTTPS public storage photos from the catalogue origin only',
    () {
      const photo =
          '$darmanBackendUrl/storage/v1/object/public/profiles/fixture.png';
      expect(PublicDirectoryDevelopmentClient.publicPhoto(photo), photo);
      for (final url in [
        'http://localhost/storage/v1/object/public/avatar.png',
        'https:/storage/v1/object/public/avatar.png',
        'https://example.com/storage/v1/object/public/avatar.png',
        '$darmanBackendUrl/storage/v1/object/sign/private/fixture.png',
        '$darmanBackendUrl/rest/v1/users',
      ]) {
        expect(PublicDirectoryDevelopmentClient.publicPhoto(url), isNull);
      }
    },
  );
}

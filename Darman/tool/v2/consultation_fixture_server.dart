import 'dart:async';
import 'dart:convert';
import 'dart:io';

const patient = '00000000-0000-4000-8000-000000000001';
const doctor = '00000000-0000-4000-8000-000000000002';
const bookingId = '00000000-0000-4000-8000-000000000003';
const roomId = '00000000-0000-4000-8000-000000000004';

typedef Json = Map<String, dynamic>;

String now() => DateTime.now().toUtc().toIso8601String();

class ConsultationFixture {
  final subscribers = <WebSocket, Map<String, List<Json>>>{};
  final messages = <Json>[];
  final events = <String>[];
  Json? booking;
  int? rating;
  int generation = 0;
  bool autoplay = false;
  bool walletReview = false;
  final receiptPaths = <String>{};
  final topUps = <Json>[];
  final ledger = <Json>[];
  Json? medicinesInterest;
  double walletBalance = 500;

  final doctorProfile = <String, dynamic>{
    'uid': doctor,
    'role': 'doctor',
    'name': 'Dr. Sara Example',
    'specialization': 'Cardiologist',
    'title': 'MBBS, FCPS',
    'is_available': true,
    'is_doctor_verified': true,
    'is_profile_completed': true,
    'consultation_fee': 1500,
    'experience_years': 8,
    'completed_consultations': 42,
    'spoken_language_codes': ['en', 'ur'],
  };

  Json get patientProfile => {
    'uid': patient,
    'role': 'patient',
    'name': 'Amina Example',
    'wallet_balance': walletReview
        ? walletBalance
        : booking == null
        ? 3200
        : 1700,
    'phone': '+920000000000',
    'gender': 'female',
    'is_profile_completed': true,
  };

  Json get room => {
    'id': roomId,
    'booking_id': bookingId,
    'patient_id': patient,
    'doctor_id': doctor,
    'is_active': true,
    'created_at': booking?['created_at'],
    'updated_at': now(),
  };

  void publish(String table, String type, Json record, [Json? previous]) {
    for (final MapEntry(key: socket, value: topics)
        in subscribers.entries.toList()) {
      if (socket.readyState != WebSocket.open) continue;
      for (final MapEntry(key: topic, value: filters) in topics.entries) {
        final ids = filters
            .where((filter) {
              if (filter['table'] != table) return false;
              final expression = filter['filter'] as String?;
              if (expression == null || expression.isEmpty) return true;
              final clauses = expression.split('=eq.');
              return clauses.length != 2 ||
                  record[clauses[0]].toString() == clauses[1];
            })
            .map((filter) => filter['id'])
            .toList();
        if (ids.isEmpty) continue;
        socket.add(
          jsonEncode([
            null,
            null,
            topic,
            'postgres_changes',
            {
              'ids': ids,
              'data': {
                'schema': 'public',
                'table': table,
                'type': type,
                'commit_timestamp': now(),
                'columns': <Object>[],
                'record': record,
                'old_record': previous ?? <String, dynamic>{},
                'errors': null,
              },
            },
          ]),
        );
      }
    }
  }

  void updateBooking(Json patch, String event) {
    final previous = Map<String, dynamic>.of(booking!);
    booking!.addAll({...patch, 'updated_at': now()});
    events.add(event);
    publish('bookings', 'UPDATE', booking!, previous);
  }

  void after(Duration delay, String stage, void Function() action) {
    final active = generation;
    Timer(delay, () {
      if (autoplay && active == generation && booking?['status'] == stage)
        action();
    });
  }

  void accept() {
    final stamp = now();
    updateBooking({
      'status': 'inProgress',
      'accepted_at': stamp,
      'started_at': stamp,
      'session_start_status': 'none',
      'session_start_responded_at': stamp,
    }, 'doctor_accepted');
  }

  void complete() {
    updateBooking({
      'status': 'completed',
      'completed_at': now(),
    }, 'doctor_completed');
  }

  void reply() {
    final stamp = now();
    final message = <String, dynamic>{
      'id': 'doctor-message-${messages.length}',
      'chat_room_id': roomId,
      'booking_id': bookingId,
      'sender_id': doctor,
      'type': 'text',
      'status': 'sent',
      'text': 'Thank you, Amina. Let’s discuss when the symptoms started.',
      'created_at': stamp,
      'updated_at': stamp,
    };
    messages.add(message);
    publish('chat_messages', 'INSERT', message);
  }

  Future<void> websocket(HttpRequest request) async {
    final socket = await WebSocketTransformer.upgrade(request);
    final topics = <String, List<Json>>{};
    subscribers[socket] = topics;
    socket.listen(
      (raw) {
        if (raw is! String) return;
        final decoded = jsonDecode(raw);
        if (decoded is! List || decoded.length != 5) return;
        final [joinRef, ref, String topic, String event, payload] = decoded;
        final response = <String, dynamic>{};
        if (event == 'phx_join') {
          final config = (payload as Map)['config'] as Map?;
          final filters = (config?['postgres_changes'] as List?) ?? [];
          topics[topic] = [
            for (final (index, filter) in filters.indexed)
              {...Map<String, dynamic>.from(filter as Map), 'id': index + 1},
          ];
          response['postgres_changes'] = topics[topic];
        } else if (event == 'phx_leave') {
          topics.remove(topic);
        }
        if (ref != null) {
          socket.add(
            jsonEncode([
              joinRef,
              ref,
              topic,
              'phx_reply',
              {'status': 'ok', 'response': response},
            ]),
          );
        }
      },
      onDone: () => subscribers.remove(socket),
      onError: (_) => subscribers.remove(socket),
    );
  }

  bool matches(Json row, Map<String, String> params) =>
      params.entries.every((entry) {
        final value = entry.value;
        if (value.startsWith('eq.'))
          return row[entry.key].toString() == value.substring(3);
        if (value.startsWith('in.(')) {
          return value
              .substring(4, value.length - 1)
              .split(',')
              .contains(row[entry.key].toString());
        }
        return true;
      });

  void respond(HttpRequest request, Object? result, [int status = 200]) {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(result));
  }

  Future<void> handle(HttpRequest request) async {
    final path = request.uri.path;
    if (path == '/realtime/v1/websocket' &&
        WebSocketTransformer.isUpgradeRequest(request)) {
      await websocket(request);
      return;
    }
    try {
      if (walletReview &&
          request.method == 'POST' &&
          path.startsWith('/storage/v1/object/wallet-receipts/$patient/')) {
        await request.drain<void>();
        final receiptPath = path.substring(
          '/storage/v1/object/wallet-receipts/'.length,
        );
        receiptPaths.add(receiptPath);
        respond(request, {'Key': 'wallet-receipts/$receiptPath'}, 201);
        return;
      }
      final body = await utf8.decoder.bind(request).join();
      final decoded = body.isEmpty ? null : jsonDecode(body);
      final json = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
      dispatch(request, path, json);
    } catch (error) {
      stderr.writeln('Fixture ${request.method} $path: $error');
      respond(request, {'message': 'Unrecognized fixture request'}, 400);
    } finally {
      await request.response.close();
    }
  }

  void dispatch(HttpRequest request, String path, Json json) {
    final segments = request.uri.pathSegments;
    final method = request.method;
    if (path == '/_fixture/state') {
      respond(request, {
        'booking': booking,
        'messages': messages,
        'rating': rating,
        'medicines_interest': medicinesInterest,
        'events': events,
      });
      return;
    }
    if (path.startsWith('/_fixture/doctor/') && method == 'POST') {
      final action = segments.last;
      switch ((action, booking?['status'])) {
        case ('accept', 'pending'):
          accept();
        case ('reply', 'inProgress'):
          reply();
        case ('complete', 'inProgress'):
          complete();
        default:
          respond(request, {'message': 'Unexpected fixture stage'}, 409);
          return;
      }
      respond(request, booking);
      return;
    }
    if (path == '/_fixture/reset' && method == 'POST') {
      generation++;
      autoplay = json['autoplay'] == true;
      walletReview = json['wallet_review'] == true;
      receiptPaths.clear();
      topUps.clear();
      ledger.clear();
      walletBalance = 500;
      booking = null;
      messages.clear();
      events.clear();
      rating = null;
      medicinesInterest = null;
      respond(request, {'reset': true, 'autoplay': autoplay});
      return;
    }
    if (walletReview &&
        path == '/functions/v1/create-manual-wallet-top-up' &&
        method == 'POST') {
      if (json['action'] == 'list_accounts') {
        respond(request, {'accounts': _reviewAccounts});
        return;
      }
      if (json['action'] == 'list_requests') {
        respond(request, {'requests': topUps.reversed.toList()});
        return;
      }
      final code = json['payment_account_code'];
      final receipt = json['receipt_url'];
      if (json.length != 2 ||
          !receiptPaths.contains(receipt) ||
          !_reviewAccounts.any((account) => account['code'] == code)) {
        respond(request, {'error': 'Invalid fixture top-up'}, 400);
        return;
      }
      final existing = topUps
          .where((row) => row['receipt_url'] == receipt)
          .firstOrNull;
      if (existing != null) {
        respond(request, {'top_up': existing});
        return;
      }
      final row = <String, dynamic>{
        'id': 'fixture-manual-${topUps.length + 1}',
        'status': 'pending',
        'payment_account_code': code,
        'receipt_url': receipt,
        'created_at': now(),
      };
      topUps.add(row);
      respond(request, {'top_up': row});
      return;
    }
    if (walletReview &&
        path == '/_fixture/top-up-decision' &&
        method == 'POST') {
      final row = topUps.where((item) => item['id'] == json['id']).firstOrNull;
      if (row == null || row['status'] != 'pending') {
        respond(request, {'error': 'Already processed or unknown'}, 409);
        return;
      }
      if (json['action'] == 'reject') {
        row['status'] = 'failed';
      } else if (json['action'] == 'approve' &&
          json['amount'] is num &&
          json['amount'] > 0) {
        final amount = (json['amount'] as num).toDouble();
        walletBalance += amount;
        row['amount'] = amount;
        row['status'] = 'succeeded';
        ledger.add({
          'id': row['id'],
          'amount': amount,
          'transaction_type': 'wallet_top_up',
          'created_at': now(),
          'balance_after': walletBalance,
        });
      } else {
        respond(request, {'error': 'Invalid decision'}, 400);
        return;
      }
      respond(request, row);
      return;
    }
    if (path == '/functions/v1/public-doctors') {
      respond(request, {
        'doctors': [
          if (json['doctor_id'] == null || json['doctor_id'] == doctor)
            doctorProfile,
        ],
      });
      return;
    }
    if (path.startsWith('/functions/v1/send-')) {
      events.add('notification_mocked:${segments.last}');
      respond(request, {'fixture': true});
      return;
    }
    if (path == '/rest/v1/rpc/save_store_interest' && method == 'POST') {
      if (json['p_city'] is! String || json['p_categories'] is! List) {
        respond(request, {'message': 'Invalid fixture interest'}, 400);
        return;
      }
      medicinesInterest = {
        'patient_id': patient,
        'display_city': json['p_city'],
        'store_categories': json['p_categories'],
        'store_consented_at': now(),
        'store_withdrawn_at': null,
      };
      respond(request, null);
      return;
    }
    if (path == '/rest/v1/rpc/withdraw_store_interest' && method == 'POST') {
      if (medicinesInterest != null)
        medicinesInterest!['store_withdrawn_at'] = now();
      respond(request, null);
      return;
    }
    if (path.startsWith('/rest/v1/rpc/')) {
      rpc(request, segments.last, json);
      return;
    }
    if (path == '/rest/v1/chat_messages' &&
        method == 'POST' &&
        booking?['status'] == 'inProgress' &&
        json['booking_id'] == bookingId &&
        json['sender_id'] == patient) {
      messages.add(json);
      events.add('patient_message');
      publish('chat_messages', 'INSERT', json);
      after(const Duration(seconds: 2), 'inProgress', reply);
      after(const Duration(seconds: 16), 'inProgress', complete);
      respond(request, json, 201);
      return;
    }
    if (method == 'GET') {
      final records = switch (path) {
        '/rest/v1/users' => [patientProfile, doctorProfile],
        '/rest/v1/bookings' => [if (booking case final row?) row],
        '/rest/v1/chat_rooms' => [if (booking != null) room],
        '/rest/v1/chat_messages' => messages.reversed.toList(),
        '/rest/v1/video_call_invites' => <Json>[],
        '/rest/v1/medicines_delivery_interest' => [
          if (medicinesInterest case final row?) row,
        ],
        _ => null,
      };
      if (records != null) {
        final filtered = records
            .where((row) => matches(row, request.uri.queryParameters))
            .toList();
        final asObject =
            request.headers.value('accept')?.contains('vnd.pgrst.object') ==
            true;
        respond(request, asObject ? filtered.firstOrNull : filtered);
        return;
      }
    }
    stderr.writeln('Unsupported fixture route: $method $path');
    respond(request, {'message': 'Unsupported fixture route'}, 404);
  }

  void rpc(HttpRequest request, String procedure, Json json) {
    switch (procedure) {
      case 'consultation_profiles':
        final ids = json['p_user_ids'];
        respond(request, [
          if (booking != null && ids is List && ids.contains(doctor))
            {
              'uid': doctor,
              'role': 'doctor',
              'name': doctorProfile['name'],
              'title': doctorProfile['title'],
              'specialization': doctorProfile['specialization'],
              'is_doctor_verified': doctorProfile['is_doctor_verified'],
            },
        ]);
      case 'consultation_server_now':
        respond(request, now());
      case 'get_pre_session_message_limit':
        respond(request, 10);
      case 'ensure_chat_room':
        respond(request, roomId);
      case 'create_patient_booking_secure'
          when walletReview && walletBalance < 1500:
        respond(request, {'message': 'Insufficient Wallet balance'}, 400);
      case 'create_patient_booking_secure'
          when booking == null && json['p_doctor_id'] == doctor:
        final stamp = now();
        booking = {
          'id': bookingId,
          'patient_id': patient,
          'doctor_id': doctor,
          'status': 'pending',
          'consultation_fee': 1500,
          'created_at': stamp,
          'updated_at': stamp,
          'patient_receipt_seen_at': null,
        };
        events.add('patient_requested');
        publish('bookings', 'INSERT', booking!);
        after(const Duration(seconds: 16), 'pending', accept);
        respond(request, booking);
      case 'get_consultation_completion':
        respond(request, {
          'booking_id': bookingId,
          'gross_fee': 1500,
          'is_doctor': false,
          'doctor_name': 'Dr. Sara Example',
          'should_show':
              booking?['status'] == 'completed' &&
              booking?['patient_receipt_seen_at'] == null,
          'already_rated': rating != null,
          'completed_at': booking?['completed_at'],
        });
      case 'submit_consultation_rating'
          when (booking?['status'] == 'completed'):
        rating = json['p_rating'] as int;
        events.add('patient_rated');
        respond(request, null);
      case 'acknowledge_consultation_completion'
          when (booking?['status'] == 'completed'):
        updateBooking({
          'patient_receipt_seen_at': now(),
        }, 'patient_acknowledged_receipt');
        respond(request, null);
      case 'get_doctor_review_summary':
        respond(request, {'average_rating': 0, 'review_count': 0});
      case 'get_doctor_reviews':
        respond(request, []);
      case 'get_my_wallet_transactions':
        respond(request, ledger);
      case 'mark_chat_room_read' || 'mark_chat_room_delivered':
        respond(request, null);
      default:
        stderr.writeln('Unsupported fixture RPC: $procedure');
        respond(request, {'message': 'Invalid fixture operation'}, 409);
    }
  }
}

const _reviewAccounts = [
  {
    'code': 'ubl',
    'country': 'PK',
    'holder': 'Review account',
    'fields': [
      {'key': 'iban', 'value': 'PK0000000000000000000000'},
    ],
  },
  {
    'code': 'sadapay',
    'country': 'PK',
    'holder': 'Review account',
    'fields': [
      {'key': 'account_number', 'value': '03000000000'},
    ],
  },
  {
    'code': 'easypaisa',
    'country': 'PK',
    'holder': 'Review account',
    'fields': [
      {'key': 'account_number', 'value': '03000000001'},
    ],
  },
  {
    'code': 'mehr_iran',
    'country': 'IR',
    'holder': 'Review account',
    'holder_fa': 'حساب آزمایشی',
    'fields': [
      {'key': 'card_number', 'value': '0000000000000000'},
      {'key': 'account_number', 'value': '000000000000000000'},
      {'key': 'sheba', 'value': 'IR000000000000000000000000'},
    ],
  },
];

Future<void> main(List<String> args) async {
  final port = args.isEmpty ? 38173 : int.parse(args.single);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('Darman consultation fixture listening on 127.0.0.1:$port');
  final fixture = ConsultationFixture();
  await for (final request in server) {
    unawaited(fixture.handle(request));
  }
}

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:harusi_digital/services/nexsms_service.dart';

void main() async {
  final client = MockClient((http.Request request) async {
    print('REQUEST HEADERS: ${jsonEncode(request.headers)}');
    print('REQUEST BODY: ${request.body}');
    return http.Response(jsonEncode({'messages': [{'id': 'dummy', 'status': 'SENT'}]}), 200,
        headers: {'content-type': 'application/json'});
  });

  final service = NexSmsService(client: client);

  try {
    await service.sendWhatsappSingle(
      bearerToken: 'dummy',
      phoneNumber: '+255712345678',
      account: 'test_account',
      template: 'test_template',
      personalisation: {
        'name': 'Test User',
        'invitation_code': 'ABC123',
        'date': '2026-05-20',
        'stadium': 'Stadium XYZ',
      },
      headerImage: {
        'file': 'https://example.com/invite.png',
        'name': 'Invitation Card',
      },
      reference: 'ref-test',
    );
  } catch (e) {
    print('ERROR: $e');
  }
}

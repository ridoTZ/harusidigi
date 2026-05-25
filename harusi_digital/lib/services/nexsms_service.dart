import 'dart:convert';

import 'package:http/http.dart' as http;

/// NexSMS / NextSMS Messaging Service API V2
/// Docs: https://documenter.getpostman.com/view/1679195/2sAYkDP1XN
///
/// Base URL: https://messaging-service.co.tz
/// Auth: Authorization: Bearer {token}
/// Send: POST api/sms/v2/text/single
class NexSmsService {
  static const String baseUrl = 'https://messaging-service.co.tz';

  final http.Client _client;

  NexSmsService({http.Client? client}) : _client = client ?? http.Client();

  /// Strips accidental "Bearer " prefix if pasted from Postman/docs.
  static String normalizeBearerToken(String raw) {
    var token = raw.trim();
    if (token.toLowerCase().startsWith('bearer ')) {
      token = token.substring(7).trim();
    }
    if (token.startsWith('"') && token.endsWith('"')) {
      token = token.substring(1, token.length - 1).trim();
    }
    return token;
  }

  static Map<String, String> authHeaders(String bearerToken) {
    final token = normalizeBearerToken(bearerToken);
    if (token.isEmpty) {
      throw SmsApiException(
        'Bearer token haipo. Weka token kutoka NexSMS API docs (si api_key:secret).',
      );
    }
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  /// POST /api/sms/v2/text/single
  Future<SmsSendResult> sendSingle({
    required String bearerToken,
    required String phoneNumber,
    required String message,
    required String senderId,
    String? reference,
  }) async {
    final uri = Uri.parse('$baseUrl/api/sms/v2/text/single');
    final ref = reference ?? DateTime.now().millisecondsSinceEpoch.toString();

    final payload = {
      'from': senderId.trim(),
      'to': _normalizePhone(phoneNumber),
      'text': message,
      'flash': 0,
      'reference': ref,
    };

    final response = await _client.post(
      uri,
      headers: authHeaders(bearerToken),
      body: jsonEncode(payload),
    );

    print('WA RESPONSE: ${response.statusCode} ${response.body}');

    return _parseSendResponse(response, ref);
  }

  /// POST /api/whatsapp/v2/text/single
  ///
  /// Example payload:
  /// {
  ///   "to": [255712345678],
  ///   "account": "harusi digital",
  ///   "template": "sendoff",
  ///   "personalisation": [{ ... }],
  ///   "header": { "image": { "file": "https://...", "name": "Invitation Card" } },
  ///   "reference": "..."
  /// }
  Future<SmsSendResult> sendWhatsappSingle({
    required String bearerToken,
    required String phoneNumber,
    required String account,
    required String template,
    Map<String, dynamic>? personalisation,
    Map<String, dynamic>? headerImage,
    String? reference,
  }) async {
    final uri = Uri.parse('$baseUrl/api/whatsapp/v2/text/single');
    final ref = reference ?? DateTime.now().millisecondsSinceEpoch.toString();

    // normalize personalisation: prefer 'invitation_code' key for templates
    Map<String, dynamic>? normalizedPersonalisation;
    if (personalisation != null && personalisation.isNotEmpty) {
      normalizedPersonalisation = Map<String, dynamic>.from(personalisation);
      if (!normalizedPersonalisation.containsKey('invitation_code') &&
          normalizedPersonalisation.containsKey('code')) {
        normalizedPersonalisation['invitation_code'] =
            normalizedPersonalisation['code'];
        normalizedPersonalisation.remove('code');
      }
    }

    final payload = {
      'to': [int.parse(_normalizePhone(phoneNumber))],
      'account': account.trim(),
      'template': template.trim(),
      if (normalizedPersonalisation != null && normalizedPersonalisation.isNotEmpty)
        'personalisation': [normalizedPersonalisation],
      if (headerImage != null) 'header': {'image': headerImage},
      'reference': ref,
    };

    print('WA PAYLOAD: ${jsonEncode(payload)}');

    final response = await _client.post(
      uri,
      headers: authHeaders(bearerToken),
      body: jsonEncode(payload),
    );

    return _parseSendResponse(response, ref);
  }

  String _normalizePhone(String raw) {
    var phone = raw.trim().replaceAll(RegExp(r'\s+'), '');
    if (phone.startsWith('+')) phone = phone.substring(1);
    if (phone.startsWith('0')) phone = '255${phone.substring(1)}';
    if (!phone.startsWith('255')) phone = '255$phone';
    return phone;
  }

  SmsSendResult _parseSendResponse(http.Response response, String reference) {
    final decoded = _decodeJson(response);

    if (response.statusCode == 401) {
      throw SmsApiException(
        decoded['message']?.toString() ??
            'Authentication failed. Angalia Bearer token yako kwenye harusi_sms_settings.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SmsApiException(_extractErrorMessage(decoded, response.statusCode));
    }

    var messageId = reference;
    var status = 'SENT';
    var responseReference = reference;

    if (decoded['messages'] is List && decoded['messages'].isNotEmpty) {
      final first = decoded['messages'].first;
      if (first is Map<String, dynamic>) {
        messageId = first['messageId']?.toString() ??
            first['id']?.toString() ??
            reference;
        final statusValue = first['status'];
        if (statusValue is Map<String, dynamic>) {
          status = statusValue['name']?.toString() ??
              statusValue['groupName']?.toString() ??
              'SENT';
        } else {
          status = statusValue?.toString() ?? 'SENT';
        }
      }
    } else {
      messageId = decoded['message_id']?.toString() ??
          decoded['id']?.toString() ??
          decoded['data']?['message_id']?.toString() ??
          reference;
      status = decoded['status']?.toString() ?? 'SENT';
    }

    responseReference = decoded['reference']?.toString() ?? responseReference;

    return SmsSendResult(
      messageId: messageId,
      status: status,
      reference: responseReference,
    );
  }

  Map<String, dynamic> _decodeJson(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic>) return body;
      if (body is Map) return Map<String, dynamic>.from(body);
      return {'message': response.body};
    } catch (_) {
      return {'message': response.body};
    }
  }

  String _extractErrorMessage(Map<String, dynamic> decoded, int statusCode) {
    return decoded['message']?.toString() ??
        decoded['error']?.toString() ??
        decoded['detail']?.toString() ??
        'HTTP $statusCode';
  }

  void dispose() => _client.close();
}

class SmsSendResult {
  final String messageId;
  final String status;
  final String? reference;

  const SmsSendResult({
    required this.messageId,
    required this.status,
    this.reference,
  });
}

class SmsApiException implements Exception {
  final String message;

  SmsApiException(this.message);

  @override
  String toString() => message;
}

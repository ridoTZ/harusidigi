import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sms_api_credentials.dart';
import '../utils/sms_template_renderer.dart';
import 'nexsms_service.dart';
import 'whatsapp_invite_service.dart';

enum InviteChannel { sms, whatsapp }

extension InviteChannelX on InviteChannel {
  String get dbValue => this == InviteChannel.whatsapp ? 'whatsapp' : 'sms';

  String get label => this == InviteChannel.whatsapp ? 'WhatsApp' : 'SMS';

  static InviteChannel fromDb(String? value) {
    return value?.toLowerCase() == 'whatsapp' ? InviteChannel.whatsapp : InviteChannel.sms;
  }
}

class SmsInviteService {
  final NexSmsService _sms;
  final SupabaseClient _client;
  final WhatsappInviteService _whatsappService;
  final Map<String, Map<String, dynamic>?> _eventCache = {};

  SmsInviteService({
    NexSmsService? sms,
    SupabaseClient? client,
  })  : _sms = sms ?? NexSmsService(),
        _client = client ?? Supabase.instance.client,
        _whatsappService = WhatsappInviteService(
          sms: sms,
          client: client,
        );

  static const _globalSettingsId = 'global';

  Future<SmsApiCredentials> loadApiCredentials() async {
    final row = await _client
        .from('harusi_sms_settings')
        .select('api_token, api_key, secret_key')
        .eq('id', _globalSettingsId)
        .maybeSingle();

    if (row == null) return const SmsApiCredentials(bearerToken: '');
    return SmsApiCredentials.fromSettingsRow(Map<String, dynamic>.from(row));
  }

  Future<List<SmsSenderOption>> loadSenderIds(InviteChannel channel) async {
    final response = await _client
        .from('harusi_sms_sender_ids')
        .select('id, sender_id, label, channel')
        .eq('is_active', true)
        .eq('channel', channel.dbValue)
        .order('sender_id');

    return List<Map<String, dynamic>>.from(response as List)
        .map(SmsSenderOption.fromMap)
        .toList();
  }

  Future<String?> loadTemplateBody(String eventId, InviteChannel channel) async {
    try {
      final row = await _client
          .from('harusi_sms_templates')
          .select('template_body')
          .eq('event_id', eventId)
          .maybeSingle();

      if (row == null) {
        return channel == InviteChannel.whatsapp
            ? SmsTemplatePlaceholders.defaultWhatsappTemplate
            : null;
      }
      return row['template_body']?.toString();
    } catch (_) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> loadTemplateBodies(String eventId) async {
    try {
      final row = await _client
          .from('harusi_sms_templates')
          .select('id, template_body')
          .eq('event_id', eventId)
          .maybeSingle();

      if (row == null) {
        return {
          'sms': null,
          'whatsapp': SmsTemplatePlaceholders.defaultWhatsappTemplate,
          'id': null,
        };
      }
      final data = Map<String, dynamic>.from(row as Map);
      return {
        'sms': data['template_body']?.toString(),
        'whatsapp': data['template_body']?.toString() ?? SmsTemplatePlaceholders.defaultWhatsappTemplate,
        'id': data['id']?.toString(),
      };
    } catch (_) {
      final row = await _client
          .from('harusi_sms_templates')
          .select('id, template_body')
          .eq('event_id', eventId)
          .maybeSingle();
      return {
        'sms': row?['template_body']?.toString(),
        'whatsapp': row?['template_body']?.toString() ?? SmsTemplatePlaceholders.defaultWhatsappTemplate,
        'id': row?['id']?.toString(),
      };
    }
  }

  Future<Map<String, dynamic>?> loadEventData(String eventId) async => _loadEventData(eventId);

  Future<SmsGuestSendResult> sendInviteToGuest({
    required String eventId,
    required Map<String, dynamic> guest,
    required InviteChannel channel,
    required String senderId,
    String? senderLabel,
    required String templateBody,
    String? whatsappTemplateName,
    String? whatsappSharedName,
    String? whatsappSharedDate,
    String? whatsappSharedStadium,
  }) async {
    final credentials = await loadApiCredentials();
    if (!credentials.isValid) {
      return SmsGuestSendResult(
        guestId: guest['id']?.toString() ?? '',
        guestName: guest['name']?.toString() ?? 'Mgeni',
        success: false,
        error:
            'Bearer token haipo. Weka api_token kwenye harusi_sms_settings (token kutoka NexSMS API docs).',
      );
    }

    final guestId = guest['id']?.toString();
    final phone = guest['phone']?.toString() ?? '';
    final name = guest['name']?.toString() ?? 'Mgeni';

    if (phone.isEmpty) {
      return SmsGuestSendResult(
        guestId: guestId ?? '',
        guestName: name,
        success: false,
        error: 'Hakuna nambari ya simu',
      );
    }

    final overrides = <String, dynamic>{
      if (whatsappSharedName?.trim().isNotEmpty == true) 'name': whatsappSharedName!.trim(),
      if (whatsappSharedDate?.trim().isNotEmpty == true) 'date': whatsappSharedDate!.trim(),
      if (whatsappSharedStadium?.trim().isNotEmpty == true) 'stadium': whatsappSharedStadium!.trim(),
    };

    final eventData = await _loadEventData(eventId);
    final guestWithLink = await _prepareGuestForLink(guest, eventId, templateBody);
    final message = renderTemplate(
      templateBody,
      guestWithLink,
      eventData: eventData,
      overrides: overrides.isEmpty ? null : overrides,
    );

    try {
      final result = channel == InviteChannel.whatsapp
          ? await _whatsappService.sendWhatsappInvite(
              bearerToken: credentials.bearerToken,
              phoneNumber: phone,
              account: senderId,
              templateName: whatsappTemplateName ?? templateBody,
              eventId: eventId,
              guest: guestWithLink,
              eventData: eventData,
              sharedName: whatsappSharedName,
              sharedDate: whatsappSharedDate,
              sharedStadium: whatsappSharedStadium,
              reference: guestId,
            )
          : await _sms.sendSingle(
              bearerToken: credentials.bearerToken,
              phoneNumber: phone,
              message: message,
              senderId: senderId,
              reference: guestId,
            );

      if (guestId != null) {
        await _client.from('harusi_sms_invite_logs').insert({
          'event_id': eventId,
          'guest_id': guestId,
          'phone': phone,
          'message_body': message,
          'provider_message_id': result.messageId,
          'provider_status': result.status,
        });
      }

      return SmsGuestSendResult(
        guestId: guestId ?? '',
        guestName: name,
        success: true,
        messageId: result.messageId,
        status: result.status,
      );
    } on SmsApiException catch (error) {
      if (guestId != null) {
        await _client.from('harusi_sms_invite_logs').insert({
          'event_id': eventId,
          'guest_id': guestId,
          'phone': phone,
          'message_body': message,
          'error_message': error.message,
        });
      }

      return SmsGuestSendResult(
        guestId: guestId ?? '',
        guestName: name,
        success: false,
        error: error.message,
      );
    } catch (error) {
      return SmsGuestSendResult(
        guestId: guestId ?? '',
        guestName: name,
        success: false,
        error: error.toString(),
      );
    }
  }

  Future<Map<String, dynamic>?> _loadEventData(String eventId) async {
    if (_eventCache.containsKey(eventId)) return _eventCache[eventId];

    final row = await _client
        .from('harusi_events')
        .select('event_date, metadata')
        .eq('id', eventId)
        .maybeSingle();

    if (row == null) {
      _eventCache[eventId] = null;
      return null;
    }

    _eventCache[eventId] = Map<String, dynamic>.from(row as Map);
    return _eventCache[eventId];
  }

  Future<Map<String, dynamic>> _prepareGuestForLink(
    Map<String, dynamic> guest,
    String eventId,
    String templateBody,
  ) async {
    if (!templateBody.contains(SmsTemplatePlaceholders.cardLink)) {
      return guest;
    }

    final enrichedGuest = Map<String, dynamic>.from(guest);
    if (enrichedGuest['card_link']?.toString().trim().isNotEmpty == true) {
      return enrichedGuest;
    }

    final guestId = guest['id']?.toString();
    final publicUrl = await _loadGuestEcardPublicUrl(eventId, guestId);
    final viewLink = _buildGuestCardLink(guest, publicUrl);
    if (viewLink.isEmpty) {
      return enrichedGuest;
    }

    enrichedGuest['public_url'] = publicUrl;
    enrichedGuest['card_link'] = await _shortenUrl(viewLink);
    return enrichedGuest;
  }

  String _buildGuestCardLink(Map<String, dynamic> guest, String? publicUrl) {
    if (publicUrl != null && publicUrl.trim().isNotEmpty) return publicUrl.trim();

    final raw = guest['guest_token']?.toString().trim().isNotEmpty == true
        ? guest['guest_token']?.toString().trim()
        : guest['qr_code']?.toString().trim();
    if (raw != null && raw.isNotEmpty) {
      if (raw.toLowerCase().startsWith('http')) {
        return raw;
      }
      return 'https://harusi.digital/invite/$raw';
    }
    return '';
  }

  Future<String?> _loadGuestEcardPublicUrl(String eventId, String? guestId) async {
    if (eventId.isEmpty || guestId == null || guestId.isEmpty) return null;
    try {
      final row = await _client
          .from('harusi_guest_ecards')
          .select('public_url')
          .eq('event_id', eventId)
          .eq('guest_id', guestId)
          .maybeSingle();
      return row?['public_url']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<String> _shortenUrl(String longUrl) async {
    try {
      final uri = Uri.parse(
        'https://tinyurl.com/api-create.php?url=${Uri.encodeComponent(longUrl)}',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final shortUrl = response.body.trim();
        if (shortUrl.startsWith('http')) {
          return shortUrl;
        }
      }
    } catch (_) {
      // ignore and fallback to the original URL
    }
    return longUrl;
  }

  String _formatEventDate(Map<String, dynamic>? eventData) {
    if (eventData == null) return '';
    final rawDate = eventData['event_date']?.toString() ??
        (eventData['metadata'] is Map<String, dynamic>
            ? (eventData['metadata'] as Map<String, dynamic>)['date']?.toString()
            : null);
    if (rawDate == null || rawDate.isEmpty) return '';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    return parsed.toIso8601String().split('T').first;
  }

  String _extractEventStadium(Map<String, dynamic>? eventData) {
    if (eventData == null) return '';
    if (eventData['metadata'] is Map<String, dynamic>) {
      final metadata = eventData['metadata'] as Map<String, dynamic>;
      return metadata['stadium']?.toString() ??
          metadata['venue']?.toString() ??
          metadata['location']?.toString() ??
          metadata['address']?.toString() ??
          '';
    }
    return '';
  }

  int _toPercent(dynamic value) {
    if (value == null) return 20;
    if (value is num) return (value * 100).round();
    final parsed = double.tryParse(value.toString());
    if (parsed == null) return 20;
    return (parsed * 100).round();
  }

  Future<List<SmsGuestSendResult>> sendInvitesToGuests({
    required String eventId,
    required List<Map<String, dynamic>> guests,
    required InviteChannel channel,
    required String senderId,
    String? senderLabel,
    required String templateBody,
    String? whatsappTemplateName,
    String? whatsappSharedName,
    String? whatsappSharedDate,
    String? whatsappSharedStadium,
    void Function(int sent, int total)? onProgress,
  }) async {
    final results = <SmsGuestSendResult>[];
    final total = guests.length;

    for (var i = 0; i < guests.length; i++) {
      final result = await sendInviteToGuest(
        eventId: eventId,
        guest: guests[i],
        channel: channel,
        senderId: senderId,
        senderLabel: senderLabel,
        templateBody: templateBody,
        whatsappTemplateName: whatsappTemplateName,
        whatsappSharedName: whatsappSharedName,
        whatsappSharedDate: whatsappSharedDate,
        whatsappSharedStadium: whatsappSharedStadium,
      );
      results.add(result);
      onProgress?.call(i + 1, total);
      if (i < guests.length - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }

    return results;
  }
}

class SmsSenderOption {
  final String id;
  final String senderId;
  final String? label;
  final InviteChannel channel;

  const SmsSenderOption({
    required this.id,
    required this.senderId,
    this.label,
    required this.channel,
  });

  factory SmsSenderOption.fromMap(Map<String, dynamic> map) {
    return SmsSenderOption(
      id: map['id']?.toString() ?? '',
      senderId: map['sender_id']?.toString() ?? '',
      label: map['label']?.toString(),
      channel: InviteChannelX.fromDb(map['channel']?.toString()),
    );
  }

  String get displayLabel {
    if (label != null && label!.trim().isNotEmpty) {
      return label!.trim();
    }
    return senderId;
  }
}

class SmsGuestSendResult {
  final String guestId;
  final String guestName;
  final bool success;
  final String? messageId;
  final String? status;
  final String? error;

  const SmsGuestSendResult({
    required this.guestId,
    required this.guestName,
    required this.success,
    this.messageId,
    this.status,
    this.error,
  });
}

import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/sms_template_renderer.dart';
import 'nexsms_service.dart';

class WhatsappInviteService {
  final NexSmsService _sms;
  final SupabaseClient _client;
  final Map<String, Map<String, dynamic>?> _ecardTemplateCache = {};

  WhatsappInviteService({NexSmsService? sms, SupabaseClient? client})
      : _sms = sms ?? NexSmsService(),
        _client = client ?? Supabase.instance.client;

  Future<SmsSendResult> sendWhatsappInvite({
    required String bearerToken,
    required String phoneNumber,
    required String account,
    required String templateName,
    required String eventId,
    required Map<String, dynamic> guest,
    required Map<String, dynamic>? eventData,
    String? sharedName,
    String? sharedDate,
    String? sharedStadium,
    String? reference,
  }) async {
    return await _sms.sendWhatsappSingle(
      bearerToken: bearerToken,
      phoneNumber: phoneNumber,
      account: account,
      template: templateName,
      personalisation: _buildPersonalisation(
        guest,
        eventData,
        sharedName: sharedName,
        sharedDate: sharedDate,
        sharedStadium: sharedStadium,
      ),
      headerImage: _buildHeaderImage(
        await _loadEcardTemplate(eventId),
        guest,
        eventData,
      ),
      reference: reference,
    );
  }

  Map<String, dynamic> _buildPersonalisation(
    Map<String, dynamic> guest,
    Map<String, dynamic>? eventData, {
    String? sharedName,
    String? sharedDate,
    String? sharedStadium,
  }) {
    final invitationCode = guest['guest_token']?.toString() ?? guest['qr_code']?.toString() ?? '';
    return {
      'name': sharedName?.trim().isNotEmpty == true
          ? sharedName!.trim()
          : guest['name']?.toString() ?? '',
      'invitation_code': invitationCode,
      'date': sharedDate?.trim().isNotEmpty == true
          ? sharedDate!.trim()
          : _formatEventDate(eventData),
      'stadium': sharedStadium?.trim().isNotEmpty == true
          ? sharedStadium!.trim()
          : _extractEventStadium(eventData),
    };
  }

  Map<String, dynamic>? _buildHeaderImage(
    Map<String, dynamic>? ecardTemplate,
    Map<String, dynamic> guest,
    Map<String, dynamic>? eventData,
  ) {
    if (ecardTemplate == null) return null;
    final imageUrl = ecardTemplate['image_url']?.toString();
    if (imageUrl == null || imageUrl.isEmpty) return null;

    return {
      'file': imageUrl,
      'name': 'Invitation Card',
    };
  }

  Future<Map<String, dynamic>?> _loadEcardTemplate(String eventId) async {
    if (_ecardTemplateCache.containsKey(eventId)) return _ecardTemplateCache[eventId];

    final row = await _client
        .from('harusi_ecard_templates')
        .select('image_url, qr_x, qr_y, qr_scale')
        .eq('event_id', eventId)
        .maybeSingle();

    if (row == null) {
      _ecardTemplateCache[eventId] = null;
      return null;
    }

    _ecardTemplateCache[eventId] = Map<String, dynamic>.from(row as Map);
    return _ecardTemplateCache[eventId];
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
}

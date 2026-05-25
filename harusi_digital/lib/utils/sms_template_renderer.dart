/// Placeholders available in SMS and WhatsApp templates (filled from guest and event data).
class SmsTemplatePlaceholders {
  static const name = '{{name}}';
  static const cardType = '{{card_type}}';
  static const code = '{{code}}';
  static const invitationCode = '{{invitation_code}}';
  static const cardLink = '{{card_link}}';
  static const date = '{{date}}';
  static const stadium = '{{stadium}}';

  static const List<SmsPlaceholderInfo> all = [
    SmsPlaceholderInfo(token: name, label: 'Jina', description: 'Jina la mgeni'),
    SmsPlaceholderInfo(
      token: cardType,
      label: 'Aina ya kadi',
      description: 'Single au Double kutoka kwa mgeni',
    ),
    SmsPlaceholderInfo(
      token: code,
      label: 'Kodi',
      description: 'Nambari ya kipekee (guest_token)',
    ),
    SmsPlaceholderInfo(
      token: invitationCode,
      label: 'Invitation code',
      description: 'Nambari ya mwaliko / guest_token',
    ),
    SmsPlaceholderInfo(
      token: cardLink,
      label: 'Kiungo cha kadi',
      description: 'Kiungo kilichoshortened cha kuangalia kadi ya mgeni',
    ),
    SmsPlaceholderInfo(
      token: date,
      label: 'Tarehe',
      description: 'Tarehe ya tukio',
    ),
    SmsPlaceholderInfo(
      token: stadium,
      label: 'Ukumbi',
      description: 'Mahali au ukumbi wa tukio',
    ),
  ];

  static const String defaultTemplate = '''Habari {{name}},

Umealikwa kwenye harusi yetu.

Aina ya kadi: {{card_type}}

Kodi yako: {{code}}''';

  static const String defaultWhatsappTemplate = '''Habari {{name}}
CODE : {{invitation_code}}
itakayofanyika tarehe {{date}}, saa {{date}} katika ukumbi wa {{stadium}}''';
}

class SmsPlaceholderInfo {
  final String token;
  final String label;
  final String description;

  const SmsPlaceholderInfo({
    required this.token,
    required this.label,
    required this.description,
  });
}

String smsCardTypeLabel(String? cardType) {
  final normalized = (cardType ?? 'single').toString().toLowerCase();
  return normalized == 'double' ? 'Double' : 'Single';
}

String smsCardTypeShortLabel(String? cardType) {
  final normalized = (cardType ?? 'single').toString().toLowerCase();
  return normalized == 'double' ? 'd' : 'single';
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

/// Renders [template] using guest fields: name, card_type, guest_token and optional event metadata.
String renderTemplate(
  String template,
  Map<String, dynamic> guest, {
  Map<String, dynamic>? eventData,
  Map<String, dynamic>? overrides,
}) {
  final name = overrides?['name']?.toString() ?? guest['name']?.toString() ?? '';
  final cardType = smsCardTypeLabel(guest['card_type']?.toString());
  final code = guest['guest_token']?.toString() ?? guest['qr_code']?.toString() ?? '';
  final invitationCode = overrides?['invitation_code']?.toString() ?? code;
  final cardLink = overrides?['card_link']?.toString() ??
      guest['card_link']?.toString() ??
      guest['public_url']?.toString() ??
      '';
  final date = _formatEventDate(eventData);
  final stadium = _extractEventStadium(eventData);

  return template
      .replaceAll(SmsTemplatePlaceholders.name, name)
      .replaceAll(SmsTemplatePlaceholders.cardType, cardType)
      .replaceAll(SmsTemplatePlaceholders.code, code)
      .replaceAll(SmsTemplatePlaceholders.invitationCode, invitationCode)
      .replaceAll(SmsTemplatePlaceholders.cardLink, cardLink)
      .replaceAll(SmsTemplatePlaceholders.date, date)
      .replaceAll(SmsTemplatePlaceholders.stadium, stadium);
}

Map<String, dynamic> sampleGuestPreviewData() {
  return {
    'name': 'Asha Mwalimu',
    'card_type': 'single',
    'guest_token': 'K7M2P',
  };
}

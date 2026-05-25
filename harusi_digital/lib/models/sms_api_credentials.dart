/// NexSMS Bearer token from harusi_sms_settings (global row).
class SmsApiCredentials {
  final String bearerToken;

  const SmsApiCredentials({required this.bearerToken});

  bool get isValid => bearerToken.trim().isNotEmpty;

  static String _normalizeBearerToken(String raw) {
    var token = raw.trim();
    if (token.toLowerCase().startsWith('bearer ')) {
      token = token.substring(7).trim();
    }
    if (token.startsWith('"') && token.endsWith('"')) {
      token = token.substring(1, token.length - 1).trim();
    }
    return token;
  }

  factory SmsApiCredentials.fromSettingsRow(Map<String, dynamic>? row) {
    if (row == null) return const SmsApiCredentials(bearerToken: '');

    // Primary: api_token = NexSMS Bearer token (from Postman Authorization section)
    final token = _normalizeBearerToken(row['api_token']?.toString() ?? '');
    return SmsApiCredentials(bearerToken: token);
  }
}
